const nodemailer = require("nodemailer");

const candidates = [
  "kurichiyarmatrimony@gmail.com",
  "kuricha8@gmail.com",
  "kurichyarmatrimony@gmail.com",
];

const pass = "pokfhfyuejkbmmbl";

async function testEmail(email) {
  const transporter = nodemailer.createTransport({
    host: "smtp.gmail.com",
    port: 465,
    secure: true,
    auth: {
      user: email,
      pass: pass,
    },
  });

  try {
    await transporter.verify();
    console.log(`🎉 SUCCESS! Password belongs to: ${email}`);
    return true;
  } catch (err) {
    console.log(`❌ Failed for ${email}: ${err.message.split("\n")[0]}`);
    return false;
  }
}

async function run() {
  for (const email of candidates) {
    const ok = await testEmail(email);
    if (ok) return;
  }
}

void run().catch(console.error);
