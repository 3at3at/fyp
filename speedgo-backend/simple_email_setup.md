# Simple Email Setup for SpeedGo OTP

## Quick Setup (No App Password Needed)

### Step 1: Add to .env file

Add these lines to your `.env` file:

```env
MAIL_MAILER=smtp
MAIL_HOST=smtp.gmail.com
MAIL_PORT=587
MAIL_USERNAME=miryamharajly@gmail.com
MAIL_PASSWORD=your-gmail-password
MAIL_ENCRYPTION=tls
MAIL_FROM_ADDRESS=miryamharajly@gmail.com
MAIL_FROM_NAME="SpeedGo"
```

### Step 2: Enable "Less secure app access"

1. Go to: https://myaccount.google.com/lesssecureapps
2. Turn ON "Allow less secure apps"
3. This will let Laravel send emails with your regular password

### Step 3: Test it

Run this command:
```bash
php test_real_email.php
```

## How it works:

1. Customer registers with their email
2. OTP is sent to their email address
3. Customer receives real email with OTP
4. Customer enters OTP in your app

## Example:
- Customer enters: john@gmail.com
- OTP sent to: john@gmail.com
- Customer checks their Gmail
- Finds email from SpeedGo with OTP code
