const functions = require("firebase-functions");
const admin = require("firebase-admin");
const axios = require("axios");

admin.initializeApp();
const db = admin.firestore();

// ============================================================================
// 1. Clean Expired Listings (Scheduled Cron Job)
// Runs every day at 12:00 AM (midnight)
// Deletes marketplace items that are older than 30 days.
// ============================================================================
exports.cleanExpiredListings = functions.pubsub
    .schedule("0 0 * * *")
    .timeZone("Asia/Kolkata")
    .onRun(async (context) => {
      const now = admin.firestore.Timestamp.now();
      // 30 days ago in seconds
      const thirtyDaysAgo = now.seconds - (30 * 24 * 60 * 60);
      const thirtyDaysAgoTimestamp = new admin.firestore.Timestamp(thirtyDaysAgo, 0);

      try {
        const expiredItemsQuery = db.collection("marketplace")
            .where("createdAt", "<", thirtyDaysAgoTimestamp);
            
        const snapshot = await expiredItemsQuery.get();

        if (snapshot.empty) {
          console.log("No expired listings found.");
          return null;
        }

        const batch = db.batch();
        let deletedCount = 0;

        snapshot.docs.forEach((doc) => {
          batch.delete(doc.ref);
          deletedCount++;
        });

        await batch.commit();
        console.log(`Successfully deleted ${deletedCount} expired listings.`);
        return null;
      } catch (error) {
        console.error("Error deleting expired listings:", error);
        return null;
      }
    });

// ============================================================================
// 2. Mandi Price Scraper (Scheduled Cron Job)
// Runs every day at 6:00 AM
// Fetches daily prices from data.gov.in and stores them in Firestore.
// ============================================================================
exports.mandiPriceScraper = functions.pubsub
    .schedule("0 6 * * *")
    .timeZone("Asia/Kolkata")
    .onRun(async (context) => {
      // NOTE: In production, store your API key in Firebase Secret Manager or config.
      // e.g. functions.config().mandi.apikey
      const apiKey = "YOUR_DATA_GOV_API_KEY"; 
      
      try {
        // Example API endpoint for daily commodity prices in India
        // This is a mockup of the actual data.gov.in API call structure
        const response = await axios.get(
            `https://api.data.gov.in/resource/9ef84268-d588-465a-a308-a864a43d0070?api-key=${apiKey}&format=json&limit=100`
        );
        
        const records = response.data.records;
        if (!records || records.length === 0) {
          console.log("No records found from Mandi API today.");
          return null;
        }

        const batch = db.batch();
        let updatedCount = 0;

        for (const record of records) {
          // record typically has: state, district, market, commodity, variety, min_price, max_price, modal_price
          const commodityId = `${record.state}_${record.market}_${record.commodity}`.replace(/\s+/g, '_').toLowerCase();
          
          const docRef = db.collection("mandi_prices").doc(commodityId);
          batch.set(docRef, {
            state: record.state,
            district: record.district,
            market: record.market,
            commodity: record.commodity,
            minPrice: parseFloat(record.min_price),
            maxPrice: parseFloat(record.max_price),
            modalPrice: parseFloat(record.modal_price),
            updatedAt: admin.firestore.FieldValue.serverTimestamp(),
          }, { merge: true });
          
          updatedCount++;
        }

        await batch.commit();
        console.log(`Successfully updated ${updatedCount} commodity prices.`);
        return null;
      } catch (error) {
        console.error("Error fetching or updating Mandi prices:", error.message);
        return null;
      }
    });

// ============================================================================
// 3. Setup FCM Push Notifications (Triggered on New Job)
// Sends a push notification to users when a new Job is posted in their area.
// ============================================================================
exports.onNewJobNotification = functions.firestore
    .document("jobs/{jobId}")
    .onCreate(async (snap, context) => {
      const jobData = snap.data();
      
      const payload = {
        notification: {
          title: "New Job Available!",
          body: `${jobData.position} in ${jobData.location} for ₹${jobData.dailyWage}/day.`,
        },
        data: {
          jobId: context.params.jobId,
          type: "job_alert"
        }
      };

      try {
        // In a real app, you would query users in the same location and send to their FCM tokens.
        // Here we send to a generic topic "jobs_{location}"
        const topic = `jobs_${jobData.location.replace(/[^a-zA-Z0-9]/g, "_").toLowerCase()}`;
        await admin.messaging().sendToTopic(topic, payload);
        console.log(`Sent job notification to topic: ${topic}`);
      } catch (error) {
        console.error("Error sending job notification:", error);
      }
    });
