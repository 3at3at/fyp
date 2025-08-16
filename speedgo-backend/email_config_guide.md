# Email Configuration Guide for SpeedGo OTP

## Option 1: Gmail SMTP (Recommended for Testing)

Add these settings to your `.env` file:

```env
MAIL_MAILER=smtp
MAIL_HOST=smtp.gmail.com
MAIL_PORT=587
MAIL_USERNAME=your-email@gmail.com
MAIL_PASSWORD=your-app-password
MAIL_ENCRYPTION=tls
MAIL_FROM_ADDRESS=your-email@gmail.com
MAIL_FROM_NAME="SpeedGo"
```

### How to get Gmail App Password:
1. Go to your Google Account settings
2. Enable 2-factor authentication
3. Generate an App Password for "Mail"
4. Use that password in MAIL_PASSWORD

## Option 2: Use Your Own Email (if you have one)

Replace the Gmail settings with your email provider's SMTP settings.

## Option 3: Keep Logging (Current Setup)

If you don't want to configure email, the system will:
- Log OTPs to Laravel logs
- Show OTP in console output
- Work perfectly for development/testing

## Quick Test

After configuring email, test with:
```bash
php test_email_otp.php
```

The OTP will be sent to the email address you use in registration.
