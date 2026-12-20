enum Gender { male, female }

enum LineageGroup { bandhu, panthi }

enum MaritalStatus { first, remarriage2nd, remarriage3rdPlus }

enum AccountStatus {
  pending,
  agentReview,
  adminReview,
  approved,
  rejected,
  banned,
}

enum ClanPhotoStatus { pending, approved, rejected }

enum ProfileStatus { active, married }

/// Subscription tiers with pricing and view quotas.
/// Free    → no subscription, no full-detail access
/// tier1/Gold → 3 months / ₹250 default (VIP_TIER1_PRICE can override it)
/// tier2/Diamond → 6 months / ₹450 default (VIP_TIER2_PRICE can override it)
/// tier3/Platinum → 12 months / ₹799 default (VIP_TIER3_PRICE can override it)
/// Stealth → 3 months / ₹200. Till Marriage is a separate ₹1499 product.
enum SubscriptionTier { free, tier1, tier2, tier3, stealth }

/// Type of media attached to a clan feed post.
enum PostType { text, video, photo, audio, promotion }

/// Notification types
enum NotificationType {
  adminBroadcast,
  newMatch,
  interestAlert,
  newMessage,
  agreementSigned,
  paymentSuccess,
  subscriptionActive,
}

/// Mutual Agreement & Arbitration Logic status
enum DisputeStatus {
  none,
  pendingReview,
  resolvedBrideDefaulted,
  resolvedGroomDefaulted,
}
