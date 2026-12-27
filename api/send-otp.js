const nodemailer = require("nodemailer");

// 1. Gmail SMTP ട്രാൻസ്പോർട്ടർ
function createTransporter() {
  const user = String(process.env.GMAIL_USER || "").trim();
  const pass = String(process.env.GMAIL_APP_PASS || "").trim();
  if (!user || !pass) return null;
  return {
    user,
    transporter: nodemailer.createTransport({
      host: "smtp.gmail.com",
      port: 465,
      secure: true,
      auth: { user, pass },
    }),
  };
}

/**
 * OTP ഇമെയിൽ അയക്കാനുള്ള ഫങ്ഷൻ
 * @param {string} recipientEmail - സ്വീകർത്താവിന്റെ ഇമെയിൽ
 * @param {string} otpCode - അയക്കേണ്ട OTP കോഡ്
 */
async function sendOtpEmail(recipientEmail, otpCode) {
  const mailer = createTransporter();
  if (!mailer) {
    return { success: false, error: "Email service is not configured (missing GMAIL_USER or GMAIL_APP_PASS)" };
  }
  const mailOptions = {
    from: `"Kurichiyar Matrimony" <${mailer.user}>`,
    to: recipientEmail,
    subject: "Your OTP Code for Kurichiyar Matrimony",
    text: `Your OTP code is: ${otpCode}. Please use this to verify your account.`,
    html: `
      <div style="font-family: Arial, sans-serif; padding: 20px; background-color: #f7f9fa;">
        <div style="max-width: 500px; margin: auto; background: white; padding: 25px; border-radius: 10px; box-shadow: 0 2px 8px rgba(0,0,0,0.05);">
          <h2 style="color: #000080; text-align: center;">കുറിച്ച്യർ മാട്രിമോണി</h2>
          <hr style="border: 0; border-top: 1px solid #eee; margin: 15px 0;" />
          <p style="font-size: 15px; color: #333;">നമസ്കാരം,</p>
          <p style="font-size: 14px; color: #555;">താങ്കളുടെ കുറിച്ച്യർ മാട്രിമോണി അക്കൗണ്ട് വെരിഫിക്കേഷനായുള്ള OTP താഴെ നൽകുന്നു:</p>
          <div style="text-align: center; margin: 25px 0;">
            <span style="font-size: 32px; font-weight: bold; letter-spacing: 6px; color: #000080; background: #eef2ff; padding: 10px 24px; border-radius: 8px; border: 1px dashed #000080;">
              ${otpCode}
            </span>
          </div>
          <p style="font-size: 12px; color: #888; text-align: center;">ഈ കോഡ് അടുത്ത 15 മിനിറ്റ് വരെ മാത്രമേ സാധുവാകൂ. മറ്റാരുമായും പങ്കുവെക്കരുത്.</p>
        </div>
      </div>
    `,
  };

  try {
    const info = await mailer.transporter.sendMail(mailOptions);
    console.log("✅ Email sent successfully:", info.response);
    return { success: true, messageId: info.messageId, response: info.response };
  } catch (error) {
    console.error("❌ Error sending email:", error);
    return { success: false, error: error.message };
  }
}

// 2. Vercel Serverless Function API Handler (POST /api/send-otp)
module.exports = async function handler(req, res) {
  // CORS Headers
  res.setHeader("Access-Control-Allow-Credentials", true);
  res.setHeader("Access-Control-Allow-Origin", "*");
  res.setHeader("Access-Control-Allow-Methods", "GET,OPTIONS,PATCH,DELETE,POST,PUT");
  res.setHeader(
    "Access-Control-Allow-Headers",
    "X-CSRF-Token, X-Requested-With, Accept, Accept-Version, Content-Length, Content-MD5, Content-Type, Date, X-Api-Version"
  );

  if (req.method === "OPTIONS") {
    return res.status(200).end();
  }

  if (req.method !== "POST") {
    return res.status(405).json({ success: false, error: "Only POST method allowed" });
  }

  try {
    const { email, otp } = req.body || {};
    if (!email || !otp) {
      return res.status(400).json({ success: false, error: "email and otp are required" });
    }

    const result = await sendOtpEmail(email, otp);
    if (result.success) {
      return res.status(200).json(result);
    } else {
      return res.status(500).json(result);
    }
  } catch (err) {
    return res.status(500).json({ success: false, error: err.message });
  }
};

// Reusable exports for Node scripts
module.exports.sendOtpEmail = sendOtpEmail;
module.exports.createTransporter = createTransporter;
