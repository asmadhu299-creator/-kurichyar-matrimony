import 'legal_strings.dart';

/// Pure English legal policy sections.
const String kLegalTcTitleEn = 'Terms & Conditions';
const String kLegalPrivacyTitleEn = 'Privacy Policy';
const String kLegalRefundTitleEn = 'Refund Policy';
const String kLegalGrievanceTitleEn = 'Grievance Officer';
const String kLegalGrievanceDescEn =
    'For any issue or complaint, please contact our admin team by email. You will receive a reply within 24 hours.';
const String kLegalNoInfoEn = 'No information available.';

const List<LegalSection> kTcSectionsEn = [
  LegalSection(heading: '1. Membership', body: 'Services in this app are restricted exclusively to members of the Kurichiyar community. Information provided during registration must be truthful.'),
  LegalSection(heading: '2. Subscription & Fees', body: 'Subscription and processing fees charged for premium features are paid voluntarily with the user\'s full consent.'),
  LegalSection(heading: '3. Code of Conduct', body: 'Abusive text, images, or videos may not be posted in the community feed. Posting unlawful content will result in account termination without prior notice.'),
  LegalSection(heading: '4. Responsibility', body: 'Users bear sole responsibility for the media files they upload.'),
];

const List<LegalSection> kPrivacySectionsEn = [
  LegalSection(heading: '1. Data Collection', body: 'User name, phone number, tharavadu details, and profile photos are stored only in a secure database.'),
  LegalSection(heading: '2. Anonymity', body: 'Your name and phone number are not visible to other users in the tharavadu feed; only your tharavadu emblem is shown.'),
  LegalSection(heading: '3. Data Security', body: 'Your phone number and personal details are never shared with third parties without your permission.'),
  LegalSection(heading: '4. Retention', body: 'Statuses you post are permanently removed from the database after 48 hours.'),
];

const List<LegalSection> kRefundSectionsEn = [
  LegalSection(heading: '1. Service Subscription', body: 'Successfully paid subscription amounts are non-refundable under any circumstances.'),
  LegalSection(heading: '2. Failed Payments', body: 'If money is debited from your bank account during payment without activating the plan, the amount will be refunded to your account within 5–7 business days per payment gateway rules.'),
];
