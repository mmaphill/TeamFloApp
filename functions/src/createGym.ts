import * as admin from "firebase-admin";
import { onCall, HttpsError } from "firebase-functions/v2/https";
import { logger } from "firebase-functions";
import { normalizeEmail } from "./invites";

/**
 * PLATFORM ADMIN: creates a new gym and invites its owner.
 *
 * Only platform admins (platformAdmins/{uid}) can call it. Every field is
 * checked again here, because anyone can call a function with made-up data.
 * An owner email that already belongs to a gym is refused.
 *
 * Creates gyms/{gymId} and invites/{email} (role: owner) in one transaction.
 * The invite sends its own email (applyInviteToExistingAccount).
 */

/** Must match GymPlans in lib/models/gym_model.dart */
const PLANS = ["community", "academy", "branded"];

const GYM_ID_PATTERN = /^[a-z0-9]+(-[a-z0-9]+)*$/;
const EMAIL_PATTERN = /^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$/;
const HEX_COLOR_PATTERN = /^#?[0-9a-fA-F]{6}$/;

function requireString(data: Record<string, unknown>, field: string): string {
    const value = data[field];
    if (typeof value !== "string" || value.trim() === "") {
        throw new HttpsError("invalid-argument", `${field} is required`);
    }
    return value.trim();
}

function optionalString(data: Record<string, unknown>, field: string): string | null {
    const value = data[field];
    if (value === undefined || value === null) return null;
    if (typeof value !== "string") {
        throw new HttpsError("invalid-argument", `${field} must be text.`);
    }
    const trimmed = value.trim();
    return trimmed === "" ? null : trimmed;
}

/// Create Gym document only accessible by administrator
export const createGym = onCall(async (request) => {
    const db = admin.firestore();

    const uid = request.auth?.uid;
    if (!uid) throw new HttpsError("unauthenticated", `Please sign in`);

    const docSnapshot = await db.doc(`platformAdmins/${uid}`).get();
    if (!docSnapshot.exists) throw new HttpsError("permission-denied", `Permission Denied`);

    // The app sends a map. This line tells TypeScript to treat it as one.
    const data = (request.data ?? {}) as Record<string, unknown>;

    const gymId = requireString(data, "gymId");
    if (gymId.length < 3 || gymId.length > 30) throw new HttpsError("invalid-argument", `Gym ID must be between 3 and 30 characters`);
    if (!GYM_ID_PATTERN.test(gymId)) throw new HttpsError("invalid-argument", `Use lowercase letters, numbers, and single hyphens`);

    const name = requireString(data, "name");
    if (name.length > 60) throw new HttpsError("invalid-argument", `Name can not be longer than 60 characters`);

    const plan = requireString(data, "plan");
    if (!PLANS.includes(plan)) throw new HttpsError("invalid-argument", `Not a Plan option`);

    const ownerEmail = normalizeEmail(requireString(data, "ownerEmail"));
    if (!EMAIL_PATTERN.test(ownerEmail)) throw new HttpsError("invalid-argument", `Email address must be a valid email address`);

    const primaryColor = optionalString(data, "primaryColor");
    if (primaryColor && !HEX_COLOR_PATTERN.test(primaryColor)) throw new HttpsError("invalid-argument", `Color must be hex code.`);

    const rawHandle = optionalString(data, "instagramHandle");
    const instagramHandle = rawHandle ? rawHandle.replace(/^@/, "") : null;
    if (instagramHandle && instagramHandle.length > 30) throw new HttpsError("invalid-argument", `Instagram handle is too long.`);

    const gymRef = db.doc(`gyms/${gymId}`);
    const inviteRef = db.doc(`invites/${ownerEmail}`);

    try {
        const existing = await admin.auth().getUserByEmail(ownerEmail);
        const userDoc = await db.doc(`users/${existing.email}`).get();
        if (typeof userDoc.get("gymId") === "string") {
            throw new HttpsError("failed-precondition", "That email already belongs to a gym.");
        }
    } catch (err: unknown) {
        if (err instanceof HttpsError) throw err;
        const code = (err as { code?: string })?.code;
        if (code !== "auth/user-not-found") throw err;
    }

    await db.runTransaction(async (tx) => {
        const [gym, invite] = await Promise.all([tx.get(gymRef), tx.get(inviteRef)]);

        if (gym.exists) throw new HttpsError("already-exists", `Gym ID already exists`);
        if (invite.exists && invite.get("status") === "pending") throw new HttpsError("already-exists", `Invite already exists`);

        tx.create(gymRef, {
            name: name,
            plan: plan,
            ownerEmail: ownerEmail,
            dataScoped: true,
            createdBy: uid,
            createdAt: admin.firestore.FieldValue.serverTimestamp(),
            ...(primaryColor ? { primaryColor } : {}),
            ...(instagramHandle ? { instagramHandle } : {}),
        });

        tx.set(inviteRef, {
            email: ownerEmail,
            gymId: gymId,
            role: "owner",
            status: "pending",
            invitedBy: uid,
            invitedByName: "Phill Nunez",
            createdAt: admin.firestore.FieldValue.serverTimestamp(),
        });
    });

    logger.info(`Gym ${gymId} has been created`, {
        name: name,
        ownerEmail: ownerEmail,
        gymId: gymId,
        createdBy: uid,
    });

    return { gymId };
});