<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>BeatPilot API Gateway | beatpilothost.yagneshbhanani.com</title>
    <link rel="icon" type="image/png" href="/images/beatpilot_favicon_32.png">
    <link rel="preconnect" href="https://fonts.googleapis.com">
    <link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
    <link href="https://fonts.googleapis.com/css2?family=Montserrat:wght@400;500;600;700;800&display=swap" rel="stylesheet">
    <style>
        :root {
            --deep-blue: #0A2D6B;
            --royal-blue: #1546B0;
            --primary-orange: #FF8C00;
            --accent-yellow: #FFC107;
            --light-gray: #F5F7FA;
            --text-dark: #1F2937;
            --text-muted: #64748B;
            --card-bg: #FFFFFF;
            --border-color: #E2E8F0;
            --success-green: #10B981;
        }

        * {
            box-sizing: border-box;
            margin: 0;
            padding: 0;
        }

        body {
            font-family: 'Montserrat', system-ui, -apple-system, sans-serif;
            background-color: var(--light-gray);
            color: var(--text-dark);
            min-height: 100vh;
            display: flex;
            flex-direction: column;
            justify-content: space-between;
            align-items: center;
            padding: 2rem 1rem;
            -webkit-font-smoothing: antialiased;
        }

        .header-top {
            width: 100%;
            max-width: 800px;
            display: flex;
            justify-content: space-between;
            align-items: center;
            margin-bottom: 2rem;
        }

        .badge-status {
            display: inline-flex;
            align-items: center;
            gap: 0.5rem;
            background: #ECFDF5;
            color: #065F46;
            font-size: 0.75rem;
            font-weight: 700;
            padding: 0.35rem 0.85rem;
            border-radius: 9999px;
            border: 1px solid #A7F3D0;
            letter-spacing: 0.03em;
        }

        .status-dot {
            width: 8px;
            height: 8px;
            background-color: var(--success-green);
            border-radius: 50%;
            box-shadow: 0 0 0 2px rgba(16, 185, 129, 0.2);
            animation: pulse 2s infinite;
        }

        @keyframes pulse {
            0% { transform: scale(0.95); box-shadow: 0 0 0 0 rgba(16, 185, 129, 0.7); }
            70% { transform: scale(1); box-shadow: 0 0 0 6px rgba(16, 185, 129, 0); }
            100% { transform: scale(0.95); box-shadow: 0 0 0 0 rgba(16, 185, 129, 0); }
        }

        .main-container {
            width: 100%;
            max-width: 680px;
            background: var(--card-bg);
            border: 1px solid var(--border-color);
            border-radius: 20px;
            padding: 3rem 2.5rem;
            text-align: center;
            box-shadow: 0 10px 25px -5px rgba(10, 45, 107, 0.05), 0 8px 10px -6px rgba(10, 45, 107, 0.03);
        }

        .brand-icon-wrapper {
            margin: 0 auto 1.5rem;
            width: 96px;
            height: 96px;
            display: flex;
            align-items: center;
            justify-content: center;
        }

        .brand-title {
            font-size: 2.25rem;
            font-weight: 800;
            color: var(--deep-blue);
            letter-spacing: -0.02em;
            margin-bottom: 0.5rem;
        }

        .brand-subtitle {
            font-size: 1rem;
            font-weight: 600;
            color: var(--royal-blue);
            margin-bottom: 1.25rem;
        }

        .gateway-url {
            display: inline-block;
            font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
            font-size: 0.85rem;
            color: var(--text-dark);
            background: #EBF2FF;
            padding: 0.5rem 1rem;
            border-radius: 8px;
            border: 1px solid #D0E1FD;
            margin-bottom: 1.75rem;
            word-break: break-all;
        }

        .description {
            font-size: 0.95rem;
            line-height: 1.6;
            color: var(--text-muted);
            margin-bottom: 2.25rem;
        }

        .feature-grid {
            display: grid;
            grid-template-columns: repeat(2, 1fr);
            gap: 1rem;
            text-align: left;
            margin-bottom: 2.25rem;
        }

        .feature-box {
            background: var(--light-gray);
            border: 1px solid #E2E8F0;
            border-radius: 12px;
            padding: 1rem;
        }

        .feature-title {
            font-size: 0.8rem;
            font-weight: 700;
            color: var(--deep-blue);
            margin-bottom: 0.25rem;
        }

        .feature-detail {
            font-size: 0.75rem;
            color: var(--text-muted);
            line-height: 1.4;
        }

        .actions-group {
            display: flex;
            gap: 1rem;
            justify-content: center;
            flex-wrap: wrap;
        }

        .btn {
            display: inline-flex;
            align-items: center;
            gap: 0.5rem;
            padding: 0.85rem 1.6rem;
            font-size: 0.875rem;
            font-weight: 700;
            border-radius: 10px;
            text-decoration: none;
            transition: all 0.2s ease;
            cursor: pointer;
        }

        .btn-primary {
            background-color: var(--deep-blue);
            color: #FFFFFF;
            border: 1px solid var(--deep-blue);
            box-shadow: 0 4px 12px rgba(10, 45, 107, 0.2);
        }

        .btn-primary:hover {
            background-color: var(--royal-blue);
            border-color: var(--royal-blue);
            transform: translateY(-1px);
        }

        .btn-outline {
            background-color: transparent;
            color: var(--deep-blue);
            border: 1px solid var(--border-color);
        }

        .btn-outline:hover {
            background-color: #F8FAFC;
            border-color: var(--royal-blue);
        }

        footer {
            margin-top: 2.5rem;
            text-align: center;
            font-size: 0.8rem;
            color: var(--text-muted);
        }

        footer a {
            color: var(--royal-blue);
            text-decoration: none;
            font-weight: 600;
        }

        footer a:hover {
            text-decoration: underline;
        }

        @media (max-width: 640px) {
            .feature-grid {
                grid-template-columns: 1fr;
            }
            .main-container {
                padding: 2rem 1.5rem;
            }
            .actions-group {
                flex-direction: column;
            }
            .btn {
                width: 100%;
                justify-content: center;
            }
        }
    </style>
</head>
<body>
    <div class="header-top">
        <span style="font-weight: 800; color: var(--deep-blue); font-size: 1.1rem; letter-spacing: -0.02em;">BeatPilot</span>
        <div class="badge-status">
            <span class="status-dot"></span>
            <span>API OPERATIONAL • TLS 1.3</span>
        </div>
    </div>

    <main class="main-container">
        <!-- Official BeatPilot Vector Emblem Mark -->
        <div class="brand-icon-wrapper">
            <svg width="96" height="96" viewBox="0 0 100 100" fill="none" xmlns="http://www.w3.org/2000/svg">
                <!-- Outer Navy Circle -->
                <circle cx="50" cy="50" r="44" fill="#0A2D6B" />
                <!-- Left Wing Feathers (Orange & Yellow) -->
                <path d="M12 40 C18 36, 28 38, 36 44 L34 49 C26 44, 18 43, 12 47 Z" fill="#FF8C00" />
                <path d="M14 49 C20 47, 28 48, 34 52 L32 57 C26 53, 20 53, 14 56 Z" fill="#FFC107" />
                <path d="M18 58 C22 56, 28 57, 32 60 L30 64 C26 62, 22 62, 18 64 Z" fill="#FF8C00" />
                <!-- Right Wing Feathers (Orange & Yellow) -->
                <path d="M88 40 C82 36, 72 38, 64 44 L66 49 C74 44, 82 43, 88 47 Z" fill="#FF8C00" />
                <path d="M86 49 C80 47, 72 48, 66 52 L68 57 C74 53, 80 53, 86 56 Z" fill="#FFC107" />
                <path d="M82 58 C78 56, 72 57, 68 60 L70 64 C74 62, 78 62, 82 64 Z" fill="#FF8C00" />
                <!-- White Location Pin -->
                <path d="M50 24 C41.7 24, 35 30.7, 35 39 C35 49.5, 47.5 67, 50 70 C52.5 67, 65 49.5, 65 39 C65 30.7, 58.3 24, 50 24 Z" fill="#FFFFFF" />
                <!-- Orange Paper Plane Icon -->
                <path d="M44 34 L58 40 L44 46 L47 40 Z" fill="#FF8C00" />
            </svg>
        </div>

        <h1 class="brand-title">BeatPilot</h1>
        <div class="brand-subtitle">Enterprise Field Sales & Order Booking API Gateway</div>

        <div class="gateway-url">
            https://beatpilothost.yagneshbhanani.com
        </div>

        <p class="description">
            The dedicated cloud backend powering offline-first mobile sales execution, multi-vendor financial year partitioning, and real-time FMCG route synchronization.
        </p>

        <div class="feature-grid">
            <div class="feature-box">
                <div class="feature-title">⚡ Synchronization Engine</div>
                <div class="feature-detail">Idempotent batch ingestion for offline Drift & SQLCipher AES-256 mobile clients.</div>
            </div>
            <div class="feature-box">
                <div class="feature-title">🛡️ Multi-Tenant Security</div>
                <div class="feature-detail">Master catalog isolation with annual partitioned financial year databases.</div>
            </div>
            <div class="feature-box">
                <div class="feature-title">🔔 Firebase Push Dispatch</div>
                <div class="feature-detail">Cloud Messaging (FCM) integration for real-time manager approvals and alerts.</div>
            </div>
            <div class="feature-box">
                <div class="feature-title">⚖️ Statutory Compliance</div>
                <div class="feature-detail">Complies with India's DPDP Act 2023 & GST 72-month statutory retention rules.</div>
            </div>
        </div>

        <div class="actions-group">
            <a href="/admin" class="btn btn-primary">
                <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect x="3" y="3" width="7" height="7"></rect><rect x="14" y="3" width="7" height="7"></rect><rect x="14" y="14" width="7" height="7"></rect><rect x="3" y="14" width="7" height="7"></rect></svg>
                Admin Web Portal
            </a>
            <a href="/api/v1/health" class="btn btn-outline">
                <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M22 12h-4l-3 9L9 3l-3 9H2"></path></svg>
                API Health Probe
            </a>
            <a href="/privacy-policy" class="btn btn-outline">
                <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M12 22s8-4 8-10V5l-8-3-8 3v7c0 6 8 10 8 10z"></path></svg>
                Privacy Policy
            </a>
        </div>
    </main>

    <footer>
        <p>© 2026 BeatPilot. Built for Enterprise FMCG & Retail Distribution.</p>
        <p style="margin-top: 0.25rem;">
            Complies with the <a href="/privacy-policy">DPDP Act (2023)</a> • Powered by Hostinger Production Infrastructure
        </p>
    </footer>
</body>
</html>
