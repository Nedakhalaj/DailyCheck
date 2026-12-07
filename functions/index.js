const { setGlobalOptions } = require("firebase-functions");
const { onSchedule } = require("firebase-functions/scheduler");
const { defineSecret } = require("firebase-functions/params");
const logger = require("firebase-functions/logger");
const { initializeApp } = require("firebase-admin/app");
const {
  getFirestore,
  Timestamp,
  FieldValue,
} = require("firebase-admin/firestore");
const { Resend } = require("resend");

initializeApp();
setGlobalOptions({ region: "europe-west1", maxInstances: 1 });

const resendApiKey = defineSecret("RESEND_API_KEY");
const ONE_DAY = 24 * 60 * 60 * 1000; // in milliseconds

// Sends one email to each contact. Returns how many emails were sent.
async function sendToContacts(resend, userID, contacts, subject, text) {
  let sent = 0;

  for (const contact of contacts) {
    const { error } = await resend.emails.send({
      from: "DailyCheck <alert@alerts.royan.se>",
      to: contact,
      subject: subject,
      text: text,
    });

    if (error) {
      logger.error(`Email failed for user ${userID}`, error);
    } else {
      sent++;
    }
  }
  return sent;
}
// Every 15 minutes: email the contacts of users who missed their deadline.
exports.checkMissedDeadlines = onSchedule(
  { schedule: "every 15 minutes", secrets: [resendApiKey] },
  async () => {
    const db = getFirestore();
    const resend = new Resend(resendApiKey.value());

    const snapshot = await db
      .collection("users")
      .where("alertSent", "==", false)
      .where("nextDeadline", "<=", Timestamp.now())
      .get();

    logger.info(`Found ${snapshot.size} missed check-ins`);

    for (const doc of snapshot.docs) {
      const contacts = doc.get("contacts") || [];
      const name = doc.get("name") || "Someone";

      // Nobody to email: mark it as handled so we don't check it again.
      if (contacts.length === 0) {
        await doc.ref.update({ alertSent: true });
        continue;
      }

      const sent = await sendToContacts(
        resend,
        doc.id,
        contacts,
        `DailyCheck: ${name} missed a check-in`,
        `${name} added you as a contact in DailyCheck ` +
          "and did not check in before their deadline today. " +
          "Please call or visit them to make sure they are okay.",
      );

      // Nobody got the email: keep alertSent false, so we try again in 15 minutes.
      if (sent === 0) {
        continue;
      }

      await doc.ref.update({
        alertSent: true,
        followUpAt: Timestamp.fromMillis(Date.now() + ONE_DAY),
        deleteAt: FieldValue.delete(),
      });
      logger.info(
        `Alert sent for user ${doc.id} to ${sent} of ${contacts.length} contacts`,
      );
    }

    // Second pass: one follow-up email 24 hours after the first alert.
    const followUps = await db
      .collection("users")
      .where("followUpAt", "<=", Timestamp.now())
      .get();

    logger.info(`Found ${followUps.size} follow-ups`);

    for (const doc of followUps.docs) {
      const contacts = doc.get("contacts") || [];
      const name = doc.get("name") || "Someone";

      // Checked in since the first alert, or no contacts: no follow-up.
      if (doc.get("alertSent") === false || contacts.length === 0) {
        await doc.ref.update({ followUpAt: FieldValue.delete() });
        continue;
      }

      const sent = await sendToContacts(
        resend,
        doc.id,
        contacts,
        `Reminder: ${name} has still not checked in`,
        `Yesterday we told you that ${name} missed a check-in in DailyCheck. ` +
          "They have still not checked in. " +
          "Please call or visit them to make sure they are okay.",
      );

      // Nobody got it: keep followUpAt, so we try again in 15 minutes.
      if (sent === 0) {
        continue;
      }
            await doc.ref.update({
        followUpAt: FieldValue.delete(),
        deleteAt: Timestamp.fromMillis(Date.now() + 30 * ONE_DAY),
      });

            logger.info(
        `Follow-up sent for user ${doc.id} to ${sent} of ${contacts.length} contacts`,
      );
    }

    // Third pass: delete users who never checked in after the reminder.
    const oldUsers = await db
      .collection("users")
      .where("deleteAt", "<=", Timestamp.now())
      .get();

    logger.info(`Found ${oldUsers.size} users to delete`);

    for (const doc of oldUsers.docs) {
      // Checked in since the reminder: keep the user.
      if (doc.get("alertSent") === false) {
        await doc.ref.update({ deleteAt: FieldValue.delete() });
        continue;
      }

      await doc.ref.delete();
      logger.info(`Deleted data for user ${doc.id}`);
    }
  },
);

