# Mobile App — Schema Additions for Admin Panel Team

This document lists every change made to the MongoDB database schema for the CoreCraft
customer mobile app. All changes are **additive only** — no existing fields were renamed,
removed, or had their type changed.

---

## Existing Collections — New Fields Added

### `customers`

| Field | Type | Default | Purpose |
|-------|------|---------|---------|
| `deviceTokens` | `String[]` | `[]` | FCM push-notification tokens (multiple devices) |
| `lastLoginAt` | `Date` | — | Timestamp of the customer's most recent OTP login |

> `otpCode` and `otpExpiry` are **not stored** on the customer document. OTP state lives
> in the separate `otprecords` collection (see below) and is deleted once verified.

---

### `professionals`

| Field | Type | Default | Purpose |
|-------|------|---------|---------|
| `deviceTokens` | `String[]` | `[]` | FCM push-notification tokens (multiple devices) |
| `lastLoginAt` | `Date` | — | Timestamp of the professional's most recent login |

---

## New Collections Added by the Mobile App

These collections are created and owned by the mobile-app backend. The admin panel may
read them freely but should treat them as owned by the mobile backend.

---

### `otprecords`

Stores OTP state during login. Each record is auto-deleted after **5 minutes** (TTL index
on `createdAt`).

| Field | Type | Required | Notes |
|-------|------|----------|-------|
| `phone` | `String` | ✓ | Customer phone number (indexed) |
| `hash` | `String` | ✓ | bcrypt hash of the 6-digit OTP |
| `expiresAt` | `Date` | ✓ | 5 minutes from creation |
| `attempts` | `Number` | — | Verification attempt counter (max 3) |
| `createdAt` | `Date` | — | TTL base field (auto-indexed) |

---

### `counters`

Auto-increment counters for human-readable codes like `BK-00001`.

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
| `updatedAt` | `Date` | Last change time |

---

### `subcategories`

Sub-categories for the service catalogue (optional grouping under a category).

| Field | Type | Required | Notes |
|-------|------|----------|-------|
| `category` | `ObjectId → categories` | ✓ | Parent category |
| `name` | `String` | ✓ | Subcategory name |
| `icon` | `String` | — | Icon URL or name |
| `image` | `String` | — | Image URL |
| `order` | `Number` | — | Display sort order (default `0`) |
| `isActive` | `Boolean` | — | Default `true` |
| `createdAt` / `updatedAt` | `Date` | — | Timestamps |

---

### `serviceareas`

Cities (and their zones/pincodes) where the app operates.

| Field | Type | Required | Notes |
|-------|------|----------|-------|
| `city` | `String` | ✓ | Unique. E.g., `"Chennai"` |
| `state` | `String` | — | Default `"Tamil Nadu"` |
| `zones` | `Array` | — | Each zone: `{ name, pincodes[] }` |
| `isActive` | `Boolean` | — | Default `true` |
| `createdAt` / `updatedAt` | `Date` | — | Timestamps |

---

### `prices`

Price configuration per service, city, and zone. Supports a **three-level fallback**:
most specific (`city + zone`) → city-only (`city + zone: ""`) → global (`city: "" + zone: ""`).

| Field | Type | Required | Notes |
|-------|------|----------|-------|
| `service` | `ObjectId → services` | ✓ | |
| `city` | `String` | ✓ | `""` = global row |
| `zone` | `String` | ✓ | `""` = city-wide row |
| `basePrice` | `Number` | ✓ | Service base price |
| `visitCharge` | `Number` | ✓ | Visit/travel charge |
| `taxPercent` | `Number` | — | Overrides default from `settings` |
| `isActive` | `Boolean` | — | Default `true` |
| `createdAt` / `updatedAt` | `Date` | — | Timestamps |

**Unique index:** `(service, city, zone)`

---

### `enquiries`

Project-type service requests where the customer posts a requirement and professionals
submit quotes. Created when `services.bookingType === "enquiry"`.

| Field | Type | Required | Notes |
|-------|------|----------|-------|
| `code` | `String` | ✓ | Unique. Format: `ENQ-00001` |
| `customer` | `ObjectId → customers` | ✓ | |
| `service` | `ObjectId → services` | ✓ | |
| `title` | `String` | ✓ | Brief description of the job |
| `description` | `String` | — | Longer details |
| `city` | `String` | — | Location |
| `media` | `String[]` | — | Uploaded image/video URLs |
| `status` | `String` | — | `open` → `quoted` → `accepted` → `closed` |
| `quotes` | `Array` | — | Embedded quote subdocuments (see below) |
| `adminNote` | `String` | — | **Internal only — never sent to app** |
| `closeReason` | `String` | — | |
| `createdAt` / `updatedAt` | `Date` | — | Timestamps |

**Embedded `quotes` subdocument:**

| Field | Type | Notes |
|-------|------|-------|
| `professional` | `ObjectId → professionals` | |
| `amount` | `Number` | Quoted price |
| `message` | `String` | Professional's message |
| `etaDays` | `Number` | Estimated completion days |
| `customerStatus` | `String` | `pending` / `approved` / `rejected` |
| `flagged` | `Boolean` | Admin flag for review |
| `flagReason` | `String` | **Internal only — never sent to app** |
| `createdAt` | `Date` | |

---

### `banners`

Promotional banners for the app home screen.

| Field | Type | Required | Notes |
|-------|------|----------|-------|
| `title` | `String` | — | Display title |
| `imageUrl` | `String` | ✓ | Full image URL |
| `link` | `String` | — | Deep-link or external URL |
| `order` | `Number` | — | Display sort order (default `0`) |
| `isActive` | `Boolean` | — | Default `true` |
| `createdAt` / `updatedAt` | `Date` | — | Timestamps |

---

### `faqs`

Frequently asked questions shown in the app.

| Field | Type | Required | Notes |
|-------|------|----------|-------|
| `question` | `String` | ✓ | |
| `answer` | `String` | ✓ | HTML or plain text |
| `order` | `Number` | — | Display sort order (default `0`) |
| `isActive` | `Boolean` | — | Default `true` |
| `createdAt` / `updatedAt` | `Date` | — | Timestamps |

---

### `contentpages`

Static content pages (terms, privacy policy, etc.) managed from the admin panel.

| Field | Type | Required | Notes |
|-------|------|----------|-------|
| `key` | `String` | ✓ | Unique. One of: `terms`, `privacy`, `cancellation_policy`, `refund_policy`, `about` |
| `title` | `String` | ✓ | Page heading |
| `body` | `String` | ✓ | HTML content |
| `isActive` | `Boolean` | — | Default `true` |
| `createdAt` / `updatedAt` | `Date` | — | Timestamps |

---

## Existing Collections — No Changes

The following collections are **read-only** from the mobile app backend and were not
modified:

- `categories` — read for home screen catalogue
- `services` — read for booking flow
- `professionals` — read for booking assignment display (name, phone only)
- `bookings` — mobile app creates and reads; admin panel continues to manage status
- `payments` — mobile app reads only; admin panel manages
- `reviews` — mobile app creates; admin panel can hide/show
- `complaints` — mobile app creates; admin panel manages

---

## Security Notes

1. **Internal notes** on `complaints` (`notes[].internal === true`) and **flagged quote
   reasons** on `enquiries` (`quotes[].flagReason`) are **never returned to the mobile app**.
2. `otprecords` are deleted (via TTL) within 5 minutes and never exposed via API.
3. Customer `blockReason`, `blockedAt`, `blockedBy` are never returned to the customer app.
