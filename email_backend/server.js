
require('dotenv').config();

const express = require('express');
const cors = require('cors');
const nodemailer = require('nodemailer');

const {
  initializeApp,
  cert,
  getApps,
} = require('firebase-admin/app');

const { getAuth } = require('firebase-admin/auth');

const {
  getFirestore,
  FieldValue,
} = require('firebase-admin/firestore');

const app = express();
const PORT = process.env.PORT || 3000;

app.use(cors());
app.use(express.json({ limit: '1mb' }));

// -------------------- FIREBASE ADMIN --------------------

if (!process.env.FIREBASE_SERVICE_ACCOUNT_PATH) {
  throw new Error('FIREBASE_SERVICE_ACCOUNT_PATH is missing in .env');
}

const serviceAccount = require(
  process.env.FIREBASE_SERVICE_ACCOUNT_PATH
);

if (!getApps().length) {
  initializeApp({
    credential: cert(serviceAccount),
  });
}

const auth = getAuth();
const db = getFirestore();

// -------------------- GMAIL CONFIGURATION --------------------

if (!process.env.GMAIL_USER || !process.env.GMAIL_APP_PASSWORD) {
  throw new Error('GMAIL_USER or GMAIL_APP_PASSWORD is missing in .env');
}

const transporter = nodemailer.createTransport({
  service: 'gmail',
  auth: {
    user: process.env.GMAIL_USER,
    pass: process.env.GMAIL_APP_PASSWORD,
  },
});

// -------------------- HELPERS --------------------

const str = (value, fallback = '') =>
  value === null || value === undefined
    ? fallback
    : String(value).trim();

const validEmail = (value) =>
  typeof value === 'string' &&
  /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(value.trim());

const escapeHtml = (value) =>
  str(value).replace(/[&<>"']/g, (character) => ({
    '&': '&amp;',
    '<': '&lt;',
    '>': '&gt;',
    '"': '&quot;',
    "'": '&#39;',
  })[character]);

const isAdmin = (uid) =>
  (process.env.ADMIN_UIDS || '')
    .split(',')
    .map((id) => id.trim())
    .filter(Boolean)
    .includes(uid);

function template(title, message, details = '') {
  return `
    <div style="font-family:Arial,sans-serif;color:#332326;
      max-width:620px;margin:auto;padding:30px;
      background:#fffaf4;border:1px solid #d7bd83">

      <div style="text-align:center;color:#3C0C0C;
        font-size:22px;font-weight:bold;letter-spacing:2px">
        EVEREST UNIVERSITY
      </div>

      <div style="height:2px;background:#c6a15b;margin:18px 0"></div>

      <h2 style="color:#5b1720">${escapeHtml(title)}</h2>

      <p style="line-height:1.7">${escapeHtml(message)}</p>

      ${details ? `<div style="line-height:1.8">${details}</div>` : ''}

      <div style="height:1px;background:#e4d3b1;margin:24px 0"></div>

      <p style="color:#806a6e">
        Regards,<br>
        <b>Everest University Team</b>
      </p>
    </div>
  `;
}

async function sendEmail({ to, subject, text, html }) {
  if (!validEmail(to)) {
    throw new Error(`Invalid recipient email: ${str(to, 'missing')}`);
  }

  return transporter.sendMail({
    from: `"Everest University" <${process.env.GMAIL_USER}>`,
    to: to.trim(),
    subject,
    text,
    html,
  });
}

// -------------------- FIREBASE AUTHENTICATION --------------------

async function requireUser(req, res, next) {
  try {
    const header = req.headers.authorization || '';

    if (!header.startsWith('Bearer ')) {
      return res.status(401).json({
        success: false,
        message: 'Firebase login token is required.',
      });
    }

    req.user = await auth.verifyIdToken(header.slice(7));
    next();
  } catch (error) {
    console.error(
      'Firebase token verification failed:',
      error.message
    );

    return res.status(401).json({
      success: false,
      message: 'Firebase authentication failed. Sign in again and retry.',
    });
  }
}

function requireAdmin(req, res, next) {
  if (!req.user || !isAdmin(req.user.uid)) {
    return res.status(403).json({
      success: false,
      message:
        'Admin access denied. Add the signed-in admin UID to ADMIN_UIDS in .env and restart the server.',
    });
  }

  next();
}

// Find student email from registration, student profile or Firebase Auth.
async function getStudentRecipient(registration) {
  const ownerUid = str(
    registration.studentUid ||
    registration.studentId ||
    registration.uid
  );

  let email = str(
    registration.studentEmail ||
    registration.email ||
    registration.student_email
  );

  if (!validEmail(email) && ownerUid) {
    const snap = await db.collection('students').doc(ownerUid).get();

    if (snap.exists) {
      const student = snap.data() || {};

      email = str(
        student.email ||
        student.studentEmail ||
        student.student_email
      );
    }
  }

  if (!validEmail(email) && ownerUid) {
    try {
      email = str((await auth.getUser(ownerUid)).email);
    } catch (error) {
      console.warn('Student Auth email lookup failed:', error.message);
    }
  }

  return { email, ownerUid };
}

// -------------------- HEALTH CHECK --------------------

app.get('/', (_req, res) => {
  res.json({
    success: true,
    message: 'Everest University email server is running.',
  });
});

app.get('/health', async (_req, res) => {
  try {
    await transporter.verify();

    res.json({
      success: true,
      smtpReady: true,
      message: 'Email server and Gmail SMTP are ready.',
    });
  } catch (error) {
    res.status(503).json({
      success: false,
      smtpReady: false,
      message: error.message,
    });
  }
});

// -------------------- TEST GMAIL --------------------

app.post('/test-email', async (req, res) => {
  try {
    const to = str(req.body?.email);

    if (!validEmail(to)) {
      return res.status(400).json({
        success: false,
        message: 'Enter a valid recipient email.',
      });
    }

    const info = await sendEmail({
      to,
      subject: 'Everest University - Test Email',
      text: 'Your university email configuration is working.',
      html: template(
        'Email test successful',
        'Your Everest University email configuration is working correctly.'
      ),
    });

    res.json({
      success: true,
      message: 'Test email accepted by Gmail.',
      recipient: to,
      messageId: info.messageId,
    });
  } catch (error) {
    console.error('Test email error:', error);

    res.status(500).json({
      success: false,
      message: error.message,
    });
  }
});

// -------------------- PASSWORD RESET EMAIL --------------------

app.post('/send-password-reset', async (req, res) => {
  try {
    const email = str(req.body?.email);

    if (!validEmail(email)) {
      return res.status(400).json({
        success: false,
        message: 'Enter a valid email address.',
      });
    }

    const link = await auth.generatePasswordResetLink(email);

    await sendEmail({
      to: email,
      subject: 'Everest University - Password Reset',
      text: `Use this link to reset your password:\n${link}`,
      html: template(
        'Password reset',
        'Use the link below to reset your password.',
        `<a href="${escapeHtml(link)}"
          style="color:#5b1720;font-weight:bold">
          Reset Password
        </a>`
      ),
    });

    res.json({
      success: true,
      message: 'Password reset email sent.',
    });
  } catch (error) {
    console.error('Password reset error:', error);

    res.status(500).json({
      success: false,
      message: error.message,
    });
  }
});

// -------------------- NEW EVENT ANNOUNCEMENT --------------------

app.post(
  '/send-event-notification',
  requireUser,
  requireAdmin,
  async (req, res) => {
    try {
      const eventId = str(req.body?.eventId);

      if (!eventId) {
        return res.status(400).json({
          success: false,
          message: 'eventId is required.',
        });
      }

      const snap = await db.collection('events').doc(eventId).get();

      if (!snap.exists) {
        return res.status(404).json({
          success: false,
          message: 'Event was not found.',
        });
      }

      const event = snap.data() || {};

      const title = str(
        event.title || event.eventTitle,
        'University event'
      );

      const date = str(event.date, 'To be announced');
      const time = str(event.time, 'To be announced');
      const venue = str(event.venue, 'To be announced');

      const description = str(
        event.description || event.details,
        'A new event has been announced by Everest University.'
      );

      const emails = new Set();

      const students = await db.collection('students').get();

      students.forEach((doc) => {
        const student = doc.data() || {};

        const email = str(
          student.email ||
          student.studentEmail ||
          student.student_email
        ).toLowerCase();

        if (validEmail(email)) emails.add(email);
      });

      const registrations = await db
        .collection('registrations')
        .where('eventId', '==', eventId)
        .get();

      registrations.forEach((doc) => {
        const registration = doc.data() || {};

        const email = str(
          registration.studentEmail ||
          registration.email ||
          registration.student_email
        ).toLowerCase();

        if (validEmail(email)) emails.add(email);
      });

      let sent = 0;
      let failed = 0;
      const errors = [];

      for (const email of emails) {
        try {
          await sendEmail({
            to: email,
            subject: `Everest University - New Event: ${title}`,

            text:
              `New event announcement\n` +
              `Event: ${title}\n` +
              `Date: ${date}\n` +
              `Time: ${time}\n` +
              `Venue: ${venue}\n` +
              `Details: ${description}`,

            html: template(
              'New event announcement',
              'A new event has been announced.',
              `<b>Event:</b> ${escapeHtml(title)}<br>
               <b>Date:</b> ${escapeHtml(date)}<br>
               <b>Time:</b> ${escapeHtml(time)}<br>
               <b>Venue:</b> ${escapeHtml(venue)}<br>
               <b>Details:</b> ${escapeHtml(description)}`
            ),
          });

          sent++;
        } catch (error) {
          failed++;
          errors.push({ email, error: error.message });

          console.error(
            'Event email failed:',
            email,
            error.message
          );
        }
      }

      res.status(failed && !sent ? 502 : 200).json({
        success: sent > 0 || emails.size === 0,
        message:
          emails.size === 0
            ? 'No student email addresses were found.'
            : `Event email delivery finished: ${sent} sent, ${failed} failed.`,
        totalRecipients: emails.size,
        sent,
        failed,
        errors: errors.slice(0, 5),
      });
    } catch (error) {
      console.error('Event announcement error:', error);

      res.status(500).json({
        success: false,
        message: error.message,
      });
    }
  }
);

// -------------------- REGISTRATION STATUS EMAIL --------------------

app.post(
  '/send-registration-notification',
  requireUser,
  async (req, res) => {
    let logRef;
    let claimed = false;

    try {
      const id = str(req.body?.registrationId);

      if (!id) {
        return res.status(400).json({
          success: false,
          message: 'registrationId is required.',
        });
      }

      const snap = await db.collection('registrations').doc(id).get();

      if (!snap.exists) {
        return res.status(404).json({
          success: false,
          message: 'Registration not found.',
        });
      }

      const registration = snap.data() || {};

      const { email, ownerUid } =
        await getStudentRecipient(registration);

      const admin = isAdmin(req.user.uid);
      const owner = ownerUid === req.user.uid;

      if (!admin && !owner) {
        return res.status(403).json({
          success: false,
          message: 'Permission denied. Check ADMIN_UIDS and studentUid.',
        });
      }

      const status = str(registration.status, 'Pending Approval');
      const notificationType = str(req.body?.notificationType);

      const supported = [
        'Pending Approval',
        'Confirmed',
        'Rejected',
        'Cancellation Requested',
        'Cancelled',
        'Cancellation Rejected',
      ];

      if (!supported.includes(status) && !notificationType) {
        return res.status(400).json({
          success: false,
          message: `Email notification is not enabled for status: ${status}`,
        });
      }

      if (
        owner &&
        !admin &&
        !['Pending Approval', 'Cancellation Requested'].includes(status)
      ) {
        return res.status(403).json({
          success: false,
          message: 'Only an admin can send this status update.',
        });
      }

      if (!validEmail(email)) {
        return res.status(400).json({
          success: false,
          message:
            'No valid student email was found in registration, students profile, or Firebase Auth.',
        });
      }

      const eventSnap = registration.eventId
        ? await db.collection('events').doc(str(registration.eventId)).get()
        : null;

      const event = eventSnap?.exists ? eventSnap.data() || {} : {};

      const eventTitle = str(
        registration.eventTitle ||
        registration.title ||
        event.title ||
        event.eventTitle,
        'University Event'
      );

      const type = notificationType ||
        status.toLowerCase().replace(/[^a-z0-9]+/g, '_');

      // Separate log keys allow distinct status notifications.
      logRef = db.collection('emailNotificationLogs').doc(`${id}_${type}`);

      const claim = await db.runTransaction(async (transaction) => {
        const old = await transaction.get(logRef);

        if (old.exists && old.data()?.sent === true) return 'sent';
        if (old.exists && old.data()?.sending === true) return 'busy';

        transaction.set(
          logRef,
          {
            registrationId: id,
            status,
            notificationType: type,
            recipient: email,
            sending: true,
            sent: false,
            updatedAt: FieldValue.serverTimestamp(),
          },
          { merge: true }
        );

        return 'claimed';
      });

      if (claim !== 'claimed') {
        return res.json({
          success: true,
          duplicate: true,
          message:
            claim === 'sent'
              ? 'This notification was already sent.'
              : 'This notification is already being processed.',
        });
      }

      claimed = true;

      const copy = {
        'Pending Approval': [
          'Registration received',
          'Your event registration has been received and is awaiting approval.',
        ],
        'Confirmed': [
          'Registration confirmed',
          'Good news! Your event registration has been confirmed.',
        ],
        'Rejected': [
          'Registration not approved',
          'Your event registration was not approved. Please contact the university team if you need help.',
        ],
        'Cancellation Requested': [
          'Cancellation request received',
          'Your cancellation request has been received and is awaiting review.',
        ],
        'Cancelled': [
          'Registration cancelled',
          'Your event registration has been cancelled.',
        ],
        'Cancellation Rejected': [
          'Cancellation request declined',
          'Your cancellation request was declined. Your event registration remains confirmed.',
        ],
      };

      const [heading, message] =
        notificationType === 'cancellation_rejected'
          ? [
              'Cancellation request declined',
              'Your cancellation request was declined. Your event registration remains confirmed.',
            ]
          : (copy[status] || [
              'Registration update',
              `Your registration status is now ${status}.`,
            ]);

      const info = await sendEmail({
        to: email,
        subject: `Everest University - ${eventTitle}: ${heading}`,

        text:
          `Hello,\n\n${message}\n\n` +
          `Event: ${eventTitle}\n` +
          `Status: ${status}\n\n` +
          `Regards,\nEverest University Team`,

        html: template(
          heading,
          message,
          `<b>Event:</b> ${escapeHtml(eventTitle)}<br>
           <b>Status:</b> ${escapeHtml(status)}`
        ),
      });

      await logRef.set(
        {
          registrationId: id,
          status,
          notificationType: type,
          recipient: email,
          sending: false,
          sent: true,
          messageId: info.messageId || null,
          sentAt: FieldValue.serverTimestamp(),
          updatedAt: FieldValue.serverTimestamp(),
        },
        { merge: true }
      );

      res.json({
        success: true,
        message: 'Registration notification accepted by Gmail.',
        recipient: email,
        status,
        messageId: info.messageId,
      });
    } catch (error) {
      console.error(
        'Registration notification error:',
        error.stack || error.message
      );

      if (logRef && claimed) {
        try {
          await logRef.set(
            {
              sending: false,
              sent: false,
              lastError: str(error.message),
              updatedAt: FieldValue.serverTimestamp(),
            },
            { merge: true }
          );
        } catch (logError) {
          console.error('Email log update failed:', logError.message);
        }
      }

      res.status(500).json({
        success: false,
        message: `Could not send registration notification: ${error.message}`,
      });
    }
  }
);

// -------------------- PARTICIPATION / CERTIFICATE EMAIL --------------------

app.post(
  '/send-participation-notification',
  requireUser,
  requireAdmin,
  async (req, res) => {
    try {
      const id = str(req.body?.registrationId);

      if (!id) {
        return res.status(400).json({
          success: false,
          message: 'registrationId is required.',
        });
      }

      const snap = await db.collection('registrations').doc(id).get();

      if (!snap.exists) {
        return res.status(404).json({
          success: false,
          message: 'Registration not found.',
        });
      }

      const registration = snap.data() || {};

      if (registration.participationConfirmed !== true) {
        return res.status(400).json({
          success: false,
          message:
            'Participation must be confirmed before sending a certificate email.',
        });
      }

      const { email } = await getStudentRecipient(registration);

      if (!validEmail(email)) {
        return res.status(400).json({
          success: false,
          message: 'No valid student email was found.',
        });
      }

      const eventSnap = registration.eventId
        ? await db.collection('events').doc(str(registration.eventId)).get()
        : null;

      const event = eventSnap?.exists ? eventSnap.data() || {} : {};

      const eventTitle = str(
        registration.eventTitle ||
        registration.title ||
        event.title ||
        event.eventTitle,
        'University Event'
      );

      const logRef = db
        .collection('emailNotificationLogs')
        .doc(`${id}_certificate_ready`);

      const claim = await db.runTransaction(async (transaction) => {
        const old = await transaction.get(logRef);

        if (old.exists && old.data()?.sent === true) return 'sent';
        if (old.exists && old.data()?.sending === true) return 'busy';

        transaction.set(
          logRef,
          {
            registrationId: id,
            status: 'Certificate Ready',
            recipient: email,
            sending: true,
            sent: false,
            updatedAt: FieldValue.serverTimestamp(),
          },
          { merge: true }
        );

        return 'claimed';
      });

      if (claim !== 'claimed') {
        return res.json({
          success: true,
          duplicate: true,
          message:
            claim === 'sent'
              ? 'Certificate email already sent.'
              : 'Certificate email is already processing.',
        });
      }

      try {
        const info = await sendEmail({
          to: email,
          subject: 'Everest University - Your participation certificate is ready',

          text:
            `Hello,\n\nYour participation in ${eventTitle} has been verified. ` +
            `Your certificate is now available in the Everest University Events app.\n\n` +
            `Please sign in to view or download it.\n\n` +
            `Regards,\nEverest University Team`,

          html: template(
            'Your certificate is ready',
            `Your participation in ${escapeHtml(eventTitle)} has been verified. Your certificate is now available in the Everest University Events app.`,
            'Please sign in to the app to view or download your certificate.'
          ),
        });

        await logRef.set(
          {
            sending: false,
            sent: true,
            messageId: info.messageId || null,
            sentAt: FieldValue.serverTimestamp(),
            updatedAt: FieldValue.serverTimestamp(),
          },
          { merge: true }
        );

        res.json({
          success: true,
          message: 'Certificate-ready email accepted by Gmail.',
          recipient: email,
          messageId: info.messageId,
        });
      } catch (error) {
        await logRef.set(
          {
            sending: false,
            sent: false,
            lastError: str(error.message),
            updatedAt: FieldValue.serverTimestamp(),
          },
          { merge: true }
        );

        throw error;
      }
    } catch (error) {
      console.error('Participation email error:', error);

      res.status(500).json({
        success: false,
        message: error.message,
      });
    }
  }
);

// -------------------- START SERVER --------------------

app.listen(PORT, () => {
  console.log(`Everest University email server running on port ${PORT}`);
});
