<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Privacy Policy &amp; Data Protection — BeatPilot</title>
    <link rel="icon" type="image/svg+xml" href="/favicon.svg">
    <link rel="alternate icon" href="/favicon.ico">
    <link rel="preconnect" href="https://fonts.googleapis.com">
    <link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
    <link href="https://fonts.googleapis.com/css2?family=Montserrat:wght@400;500;600;700;800&display=swap" rel="stylesheet">
    <style>
        :root {
            --primary: #0A2D6B;
            --royal-blue: #1546B0;
            --orange: #FF8C00;
            --yellow: #FFC107;
            --bg-light: #F5F7FA;
            --text-dark: #1F2937;
            --text-muted: #4B5563;
            --border: #E2E8F0;
        }
        * { box-sizing: border-box; margin: 0; padding: 0; }
        body {
            font-family: 'Montserrat', -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif;
            background-color: var(--bg-light);
            color: var(--text-dark);
            line-height: 1.6;
            padding: 0;
        }
        header {
            background-color: var(--primary);
            color: white;
            padding: 2.5rem 1.5rem;
            text-align: center;
            border-bottom: 4px solid var(--orange);
        }
        .header-logo {
            display: inline-flex;
            align-items: center;
            gap: 12px;
            margin-bottom: 0.75rem;
        }
        .header-logo img { height: 42px; }
        h1 { font-size: 1.85rem; font-weight: 800; }
        .meta { font-size: 0.85rem; color: #93C5FD; margin-top: 0.35rem; }
        .container {
            max-width: 900px;
            margin: 2rem auto;
            background: white;
            padding: 2.5rem;
            border-radius: 14px;
            border: 1px solid var(--border);
            box-shadow: 0 4px 18px rgba(10, 45, 107, 0.05);
        }
        h2 {
            color: var(--primary);
            font-size: 1.25rem;
            font-weight: 700;
            margin-top: 2rem;
            margin-bottom: 0.75rem;
            padding-bottom: 0.35rem;
            border-bottom: 2px solid #EBF2FF;
        }
        p, li { color: var(--text-muted); font-size: 0.95rem; margin-bottom: 0.75rem; }
        ul { padding-left: 1.5rem; margin-bottom: 1rem; }
        li { margin-bottom: 0.35rem; }
        .badge {
            display: inline-block;
            background: #EBF2FF;
            color: var(--royal-blue);
            font-size: 0.75rem;
            font-weight: 700;
            padding: 4px 10px;
            border-radius: 999px;
            margin-bottom: 1rem;
        }
        .alert-box {
            background: #FFF7ED;
            border: 1px solid #FFEDD5;
            border-left: 4px solid var(--orange);
            padding: 1rem 1.25rem;
            border-radius: 8px;
            margin: 1.5rem 0;
        }
        .alert-box strong { color: #C2410C; }
        .grid-2 {
            display: grid;
            grid-template-columns: 1fr 1fr;
            gap: 1.25rem;
            margin: 1rem 0;
        }
        .card {
            background: #F8FAFC;
            border: 1px solid var(--border);
            border-radius: 10px;
            padding: 1.25rem;
        }
        .card h3 { font-size: 0.95rem; font-weight: 700; color: var(--primary); margin-bottom: 0.5rem; }
        footer {
            text-align: center;
            padding: 2rem;
            font-size: 0.85rem;
            color: var(--text-muted);
        }
        a { color: var(--royal-blue); text-decoration: none; font-weight: 600; }
        a:hover { text-decoration: underline; }
        @media (max-width: 640px) {
            .container { padding: 1.5rem; margin: 1rem; }
            .grid-2 { grid-template-columns: 1fr; }
        }
    </style>
</head>
<body>

<header>
    <div class="header-logo">
        <img src="/images/beatpilot_logo_white.svg" alt="BeatPilot" onerror="this.onerror=null;this.src='/images/beatpilot_logo.png';">
    </div>
    <h1>Privacy Policy &amp; Data Protection</h1>
    <div class="meta">Compliance with the Digital Personal Data Protection Act, 2023 (DPDP Act, India) &amp; Google Play Store Developer Guidelines</div>
</header>

<div class="container">
    <span class="badge">Effective Date: November 24, 2026</span>

    <p>BeatPilot ("we", "our", or "the Platform") is a proprietary B2B field sales order booking, route management, and distribution platform. This Privacy Policy informs Data Principals (field sales executives, distribution managers, retail shop owners, and enterprise administrators) of our practices regarding the collection, processing, storage, and erasure of personal data.</p>

    <h2>1. Notice Under DPDP Act, 2023 (Section 5)</h2>
    <p>We process personal data solely for explicit, lawful purposes connected with business operations:</p>
    <ul>
        <li><strong>Field Sales Booking:</strong> Recording orders placed by licensed retail outlets on assigned daily beats.</li>
        <li><strong>Fulfillment &amp; Dispatch:</strong> Enabling FMCG distributors to fulfill orders and issue statutory GST invoices.</li>
        <li><strong>Offline Synchronization:</strong> Reliably syncing recorded field data when returning to cellular connectivity.</li>
        <li><strong>Access Control:</strong> Verifying authorized employee identity and preventing unauthorized multi-device access.</li>
    </ul>

    <h2>2. Categories of Personal Data Collected</h2>
    <div class="grid-2">
        <div class="card">
            <h3>User &amp; Executive Data</h3>
            <ul>
                <li>Full Name &amp; Employee ID</li>
                <li>Username &amp; Password (Hashed via Bcrypt/Argon2)</li>
                <li>Mobile Phone Number</li>
                <li>Assigned Vendor / Distributor ID</li>
                <li>Last Login &amp; Device Activity Timestamps</li>
            </ul>
        </div>
        <div class="card">
            <h3>Retailer / Party Data</h3>
            <ul>
                <li>Retail Shop Establishment Name</li>
                <li>Proprietor / Owner Name</li>
                <li>Shop Physical Address &amp; Beat Area</li>
                <li>Commercial Phone Number</li>
                <li>Order &amp; Booking Quantity History</li>
            </ul>
        </div>
    </div>

    <h2>3. Security Safeguards (DPDP Section 8(5))</h2>
    <p>BeatPilot implements enterprise-grade technical and organizational safeguards:</p>
    <ul>
        <li><strong>Transit Encryption:</strong> All mobile API and web communication requires Transport Layer Security (TLS 1.2/1.3) with HSTS.</li>
        <li><strong>Device At-Rest Encryption:</strong> Local mobile SQLite databases are encrypted via SQLCipher (AES-256) with dynamic keys managed in the Android Keystore.</li>
        <li><strong>Multi-Tenant Relational Isolation:</strong> Master distributor accounts and annual financial year databases are isolated with strict tenant-scoping controls.</li>
        <li><strong>No Cleartext Backups:</strong> Android application backups are strictly disabled (<code>android:allowBackup="false"</code>) to prevent unauthorized extraction.</li>
    </ul>

    <h2>4. Data Retention &amp; Storage Limitation</h2>
    <p>Personal data is retained only for the duration required to accomplish the legitimate business purposes for which it was collected. Transactional sales invoices and booking records are retained for a statutory period of <strong>72 months (6 years)</strong> as mandated by the Indian Goods and Services Tax (GST) Act, 2017.</p>

    <h2 id="deletion">5. Data Principal Rights &amp; Account Deletion (Google Play Compliance)</h2>
    <p>Under Section 11, 12, and 13 of the DPDP Act 2023 and Google Play User Data policies, users have comprehensive rights:</p>
    <ul>
        <li><strong>Right to Access:</strong> View all stored personal data or export it in JSON format directly via <code>GET /api/v1/me/export-data</code>.</li>
        <li><strong>Right to Correction:</strong> Request updates or corrections of inaccurate shop or user profile information.</li>
        <li><strong>Right to Erasure / Account Deletion:</strong> Users can request immediate account deactivation and anonymization:
            <ul>
                <li><strong>In-App:</strong> Open the BeatPilot mobile app &rarr; Profile &rarr; Privacy &amp; Data Rights &rarr; Delete Account.</li>
                <li><strong>Online / Web:</strong> Email your verified deletion request with username to <a href="mailto:privacy@beatpilot.app">privacy@beatpilot.app</a>.</li>
            </ul>
        </li>
    </ul>

    <div class="alert-box">
        <strong>Google Play Account Deletion Notice:</strong> Upon initiating account deletion, all active session tokens and registered device IDs are permanently destroyed. Personal profile details (name, phone, credentials) are immediately erased and anonymized. Historical order logs are decoupled from personal identity and preserved strictly for statutory tax and audit compliance.
    </div>

    <h2>6. Grievance Redressal Mechanism (DPDP Section 8(10))</h2>
    <p>If you have any questions, concerns, or grievances regarding the processing of your personal data, you may reach our designated Grievance Officer:</p>
    <div class="card">
        <h3>Data Protection &amp; Grievance Officer</h3>
        <p><strong>Department:</strong> BeatPilot Legal &amp; Data Compliance Cell</p>
        <p><strong>Email:</strong> <a href="mailto:grievance@beatpilot.app">grievance@beatpilot.app</a></p>
        <p><strong>Response Timeline:</strong> We acknowledge complaints within 48 hours and resolve verified grievances within 30 days as mandated by law.</p>
    </div>

    <h2>7. Children's Privacy</h2>
    <p>BeatPilot is an enterprise B2B sales management platform intended exclusively for authorized business personnel aged 18 and older. We do not knowingly collect, solicit, or process personal data from minors.</p>
</div>

<footer>
    &copy; 2026 BeatPilot. All rights reserved. Powered by the BeatPilot Enterprise Distribution Platform.
</footer>

</body>
</html>
