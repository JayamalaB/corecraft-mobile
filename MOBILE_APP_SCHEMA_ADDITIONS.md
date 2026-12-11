# Mobile App — Schema Additions for Admin Panel Team

This document lists every change made to the MongoDB database schema for the CoreCraft
customer mobile app. All changes are **additive only** — no existing fields were renamed,
removed, or had their type changed.

---

## Existing Collections — New Fields Added

### `customers`

**`addresses[]` subdocument — new/changed fields:**

| Field | Type | Default | Purpose |
|-------|------|---------|---------|
| `addresses[].label` | `String` enum | `'Home'` | Added `'Shop'` and `'Office'` to the existing `'Home' \| 'Work' \| 'Other'` enum |
| `addresses[].landmark` | `String` | — | Optional landmark ("Near bus stand") |

**Top-level new fields:**

| Field | Type | Default | Purpose |
|-------|------|---------|---------|
| `deviceTokens` | `String[]` | `[]` | FCM push-notification tokens (multiple devices) |
| `lastLoginAt` | `Date` | — | Timestamp of the customer's most recent OTP login |

---

### `professionals`

| Field | Type | Default | Purpose |
|-------|------|---------|---------|
| `deviceTokens` | `String[]` | `[]` | FCM push-notification tokens (multiple devices) |
| `lastLoginAt` | `Date` | — | Timestamp of the professional's most recent login |

---

### `bookings`

| Field | Type | Default | Purpose |
|-------|------|---------|---------|
| `paymentMode` | `String` enum | — | `'online'` (Razorpay) or `'offline'` (cash/UPI to technician). Set at booking creation by the customer. |

---

### `enquiries`

**New top-level fields:**

| Field | Type | Default | Purpose |
|-------|------|---------|---------|
| `propertyType` | `String` | — | Home / Shop / Office / Other — from the requirements form |
| `scheduledAt` | `Date` | — | Customer's preferred appointment date |
| `timeSlot` | `String` enum | — | `'morning' \| 'afternoon' \| 'evening'` |
| `addressText` | `String` | — | Full address text for the job site |

**`quotes[]` subdocument — new fields:**

| Field | Type | Default | Purpose |
|-------|------|---------|---------|
| `quotes[].lineItems` | `Array` | `[]` | Itemised breakdown: `{ name, qty, unitPrice, total }` |
| `quotes[].version` | `Number` | `1` | Version counter; incremented by admin on each revision |
| `quotes[].validTill` | `Date` | — | Quotation validity date shown on screen |
| `quotes[].discount` | `Number` | `0` | Discount amount in ₹ |
| `quotes[].teamNote` | `String` | — | Note from the CoreCraft team shown to customer (e.g. "Price includes 1 year support") |
| `quotes[].customerStatus` | enum | — | Added `'revision_requested'` to existing `'pending' \| 'approved' \| 'rejected'` |

---

### `reviews`

| Field | Type | Default | Purpose |
|-------|------|---------|---------|
| `tags` | `String[]` | `[]` | Customer-selected "What went well?" tags (e.g. `["On time", "Professional"]`) |

---

## New Collections Added by the Mobile App

These collections are created and owned by the mobile-app backend.

---

### `otprecords`

Stores OTP state during login. Each record is auto-deleted after **5 minutes** (TTL index).

| Field | Type | Required | Notes |
|-------|------|----------|-------|
| `phone` | `String` | ✓ | Customer phone number |
| `role` | `String` | ✓ | `'customer'` |
| `hash` | `String` | ✓ | bcrypt hash of the 6-digit OTP |
| `expiresAt` | `Date` | ✓ | 5 minutes from creation |
| `attempts` | `Number` | — | Verification attempt counter (max 5) |
| `createdAt` | `Date` | — | TTL base field |

---

### `notifications`

In-app notifications for the customer. Auto-deleted after **90 days** (TTL index).

| Field | Type | Required | Notes |
|-------|------|----------|-------|
| `customer` | `ObjectId → customers` | ✓ | |
| `type` | `String` enum | ✓ | `booking_update \| payment \| quote_received \| review_reminder \| system` |
| `title` | `String` | ✓ | Notification heading |
| `body` | `String` | ✓ | Notification text |
| `data` | `Map<String,String>` | — | Extra key-value pairs (e.g. `{bookingId: "..."}`) |
| `isRead` | `Boolean` | — | Default `false` |
| `createdAt` | `Date` | — | TTL base field |

---

### `counters`

Auto-increment counters for human-readable codes.

| Field | Type | Notes |
|-------|------|-------|
| `_id` | `String` | Prefix (`BK`, `ENQ`, `CMP`, etc.) |
| `seq` | `Number` | Current sequence value |

---

### `settings`

Key-value store for runtime configuration (tax %, visit charge defaults, etc.).

| Field | Type | Notes |
|-------|------|-------|
| `_id` | `String` | Setting key |
| `value` | `Mixed` | JSON value |

---

### `subcategories`

Sub-categories for the service catalogue.

| Field | Type | Required | Notes |
|-------|------|----------|-------|
| `category` | `ObjectId → categories` | ✓ | Parent category |
| `name` | `String` | ✓ | |
| `icon` | `String` | — | |
| `image` | `String` | — | |
| `order` | `Number` | — | Display sort order (default `0`) |
| `isActive` | `Boolean` | — | Default `true` |

---

### `serviceareas`

Cities (and their zones/pincodes) where the app operates.

| Field | Type | Required | Notes |
|-------|------|----------|-------|
| `city` | `String` | ✓ | Unique |
| `state` | `String` | — | Default `'Tamil Nadu'` |
| `zones` | `Array` | — | Each: `{ name, pincodes[] }` |
| `isActive` | `Boolean` | — | Default `true` |

---

### `prices`

Price configuration per service, city, and zone. Three-level fallback:
`city + zone` → `city only` → `global (city: "")`.

| Field | Type | Required | Notes |
|-------|------|----------|-------|
| `service` | `ObjectId → services` | ✓ | |
| `city` | `String` | ✓ | `""` = global row |
| `zone` | `String` | ✓ | `""` = city-wide row |
| `basePrice` | `Number` | ✓ | |
| `visitCharge` | `Number` | ✓ | |
| `taxPercent` | `Number` | — | Overrides `settings.pricing.defaultTaxPercent` |
| `isActive` | `Boolean` | — | Default `true` |

**Unique index:** `(service, city, zone)`

---

### `enquiries` *(new collection)*

Project-type requests where the customer posts a job and professionals quote.
Used when `services.bookingType === "enquiry"`.

| Field | Type | Required | Notes |
|-------|------|----------|-------|
| `code` | `String` | ✓ | Unique. Format: `ENQ-00001` |
| `customer` | `ObjectId → customers` | ✓ | |
| `service` | `ObjectId → services` | ✓ | |
| `title` | `String` | ✓ | Auto-generated from service name if not provided |
| `description` | `String` | — | |
| `propertyType` | `String` | — | Home / Shop / Office / Other |
| `scheduledAt` | `Date` | — | Preferred appointment date |
| `timeSlot` | `String` enum | — | `morning \| afternoon \| evening` |
| `addressText` | `String` | — | Job site address |
| `city` | `String` | — | |
| `media` | `String[]` | — | Uploaded image/video URLs (max 5) |
| `status` | `String` enum | — | `open → quoted → accepted → closed` |
| `quotes` | `Array` | — | Embedded quote subdocuments |
| `adminNote` | `String` | — | **Internal only — never sent to app** |
| `closeReason` | `String` | — | |

---

### `banners`

| Field | Type | Required | Notes |
|-------|------|----------|-------|
| `title` | `String` | — | |
| `imageUrl` | `String` | ✓ | |
| `link` | `String` | — | Deep-link or external URL |
| `order` | `Number` | — | Default `0` |
| `isActive` | `Boolean` | — | Default `true` |

---

### `faqs`

| Field | Type | Required | Notes |
|-------|------|----------|-------|
| `question` | `String` | ✓ | |
| `answer` | `String` | ✓ | HTML or plain text |
| `order` | `Number` | — | Default `0` |
| `isActive` | `Boolean` | — | Default `true` |

---

### `contentpages`

| Field | Type | Required | Notes |
|-------|------|----------|-------|
| `key` | `String` | ✓ | Unique. One of: `terms \| privacy \| cancellation_policy \| refund_policy \| about` |
| `title` | `String` | ✓ | |
| `body` | `String` | ✓ | HTML content |
| `isActive` | `Boolean` | — | Default `true` |

---

## Security Notes

1. `enquiries.adminNote` and `quotes[].flagReason` are **never returned to the mobile app**.
2. `complaints.notes[]` (all, internal and public) are **never returned to the mobile app**.
3. `customers.blockReason`, `blockedAt`, `blockedBy` are **never returned to the customer app**.
4. `otprecords` are deleted by MongoDB TTL within 5 minutes and never exposed via API.
5. Customer `deviceTokens` are **never returned** to the customer — write-only from the app.
