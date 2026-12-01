const {setGlobalOptions} = require("firebase-functions");
const {onSchedule} = require("firebase-functions/scheduler");
const {defineSecret} = require("firebase-functions/params");
const logger = require("firebase-functions/logger");
const {initializeApp} = require("firebase-admin/app");
const {getFirestore, Timestamp} = require("firebase-admin/firestore");
const {Resend} = require("resend");

initializeApp();
setGlobalOptions({region: "europe-west1", maxInstances: 1});

const resendApiKey = defineSecret("RESEND_API_KEY");

// Every 15 minutes: email the contacts of users who missed their deadline.
exports.checkMissedDeadlines = onSchedule(
  {schedule: "every 15 minutes", secrets: [resendApiKey]},
  async () => {
    const db = getFirestore();
    const resend = new Resend(resendApiKey.value());

    const snapshot = await db.collection("users")
      .where("alertSent", "==", false)
      .where("nextDeadline", "<=", Timestamp.now())
      .get();

    logger.info(`Found ${snapshot.size} missed check-ins`);

    for (const doc of snapshot.docs) {
      const contacts = doc.get("contacts") || [];
      const name = doc.get("name") || "Someone";

      // Nobody to email: mark it as handled so we don't check it again.
      if (contacts.length === 0) {
        await doc.ref.update({alertSent: true});
        continue;
      }

            let sent = 0;

      for (const contact of contacts) {
        const {error} = await resend.emails.send({
          from: "DailyCheck <onboarding@resend.dev>",
          to: contact,
          subject: `DailyCheck: ${name} missed a check-in`,
          text: `${name} added you as a contact in DailyCheck ` +
            "and did not check in before their deadline today. " +
            "Please call or visit them to make sure they are okay.",
        });

        if (error) {
          logger.error(`Email failed for user ${doc.id}`, error);
        } else {
          sent++;
        }
      }

      // Nobody got the email: keep alertSent false, so we try again in 15 minutes.
      if (sent === 0) {
        continue;
      }

      await doc.ref.update({alertSent: true});
      logger.info(`Alert sent for user ${doc.id} to ${sent} of ${contacts.length} contacts`);

    }
  },
);
