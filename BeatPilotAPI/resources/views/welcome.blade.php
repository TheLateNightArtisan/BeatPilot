<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>BeatPilot | Enterprise Field Sales & Order Booking</title>
    <link rel="icon" type="image/png" href="{{ asset('images/beatpilot_icon.png') }}">
    <link rel="apple-touch-icon" href="{{ asset('images/beatpilot_icon.png') }}">
    <link rel="preconnect" href="https://fonts.googleapis.com">
    <link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
    <link href="https://fonts.googleapis.com/css2?family=Montserrat:wght@400;500;600;700;800&display=swap" rel="stylesheet">
    <style>
        :root {
            --deep-blue: #0A2D6B;
            --royal-blue: #1546B0;
            --primary-orange: #FF8C00;
            --accent-yellow: #FFC107;
            --light-gray: #F8FAFC;
            --text-dark: #0F172A;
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
            padding: 2.5rem 1rem;
            -webkit-font-smoothing: antialiased;
        }

        .header-top {
            width: 100%;
            max-width: 760px;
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
            border-radius: 24px;
            padding: 3.5rem 2.5rem;
            text-align: center;
            box-shadow: 0 20px 25px -5px rgba(10, 45, 107, 0.05), 0 8px 10px -6px rgba(10, 45, 107, 0.03);
        }

        .brand-icon-wrapper {
            margin: 0 auto 1.5rem;
            display: flex;
            align-items: center;
            justify-content: center;
        }

        .brand-app-icon {
            width: 104px;
            height: 104px;
            border-radius: 24px;
            box-shadow: 0 16px 32px -4px rgba(10, 45, 107, 0.22), 0 6px 12px -2px rgba(255, 140, 0, 0.15);
            object-fit: cover;
            transition: transform 0.3s cubic-bezier(0.16, 1, 0.3, 1), box-shadow 0.3s ease;
        }

        .brand-app-icon:hover {
            transform: scale(1.05);
            box-shadow: 0 20px 36px -4px rgba(10, 45, 107, 0.28), 0 8px 16px -2px rgba(255, 140, 0, 0.2);
        }

        .brand-title {
            font-size: 2.25rem;
            font-weight: 800;
            color: var(--deep-blue);
            letter-spacing: -0.03em;
            margin-bottom: 0.5rem;
        }

        .brand-subtitle {
            font-size: 1.05rem;
            font-weight: 600;
            color: var(--royal-blue);
            margin-bottom: 1.5rem;
        }

        .description {
            font-size: 0.95rem;
            line-height: 1.6;
            color: var(--text-muted);
            margin-bottom: 2.5rem;
        }

        .feature-grid {
            display: grid;
            grid-template-columns: repeat(2, 1fr);
            gap: 1rem;
            text-align: left;
            margin-bottom: 2.5rem;
        }

        .feature-box {
            background: #F8FAFC;
            border: 1px solid var(--border-color);
            border-radius: 14px;
            padding: 1.1rem;
        }

        .feature-title {
            font-size: 0.85rem;
            font-weight: 700;
            color: var(--deep-blue);
            margin-bottom: 0.35rem;
        }

        .feature-detail {
            font-size: 0.78rem;
            color: var(--text-muted);
            line-height: 1.45;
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
            padding: 0.9rem 1.8rem;
            font-size: 0.875rem;
            font-weight: 700;
            border-radius: 12px;
            text-decoration: none;
            transition: all 0.2s ease;
            cursor: pointer;
        }

        .btn-primary {
            background-color: var(--deep-blue);
            color: #FFFFFF;
            border: 1px solid var(--deep-blue);
            box-shadow: 0 4px 14px rgba(10, 45, 107, 0.2);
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
            background-color: #F1F5F9;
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
                padding: 2.5rem 1.5rem;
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
        <a href="/" style="display: flex; align-items: center; gap: 10px; text-decoration: none;">
            <img src="{{ asset('images/beatpilot_icon.png') }}" alt="BeatPilot Icon" style="height: 38px; width: 38px; border-radius: 9px; box-shadow: 0 4px 10px rgba(10, 45, 107, 0.15);">
            <span style="font-weight: 800; color: var(--deep-blue); font-size: 1.25rem; letter-spacing: -0.02em;">BeatPilot</span>
        </a>
        <div class="badge-status">
            <span class="status-dot"></span>
            <span>SYSTEM OPERATIONAL</span>
        </div>
    </div>

    <main class="main-container">
        <!-- Official BeatPilot App Icon -->
        <div class="brand-icon-wrapper">
            <img src="{{ asset('images/beatpilot_icon.png') }}" alt="BeatPilot App Icon" class="brand-app-icon">
        </div>

        <h1 class="brand-title">BeatPilot</h1>
        <div class="brand-subtitle">Enterprise Field Sales & Order Booking Platform</div>

        <p class="description">
            The dedicated cloud infrastructure powering offline-first mobile sales execution, multi-vendor financial year partitioning, and real-time FMCG route synchronization.
        </p>

        <div class="feature-grid">
            <div class="feature-box">
                <div class="feature-title">⚡ Synchronization Engine</div>
                <div class="feature-detail">Idempotent batch ingestion for offline encrypted mobile field sales teams.</div>
            </div>
            <div class="feature-box">
                <div class="feature-title">🛡️ Multi-Tenant Architecture</div>
                <div class="feature-detail">Master catalog isolation with annual partitioned financial year records.</div>
            </div>
            <div class="feature-box">
                <div class="feature-title">🔔 Instant Notification Dispatch</div>
                <div class="feature-detail">Real-time alerts for booking dispatch, order confirmations, and approvals.</div>
            </div>
            <div class="feature-box">
                <div class="feature-title">⚖️ Statutory Compliance</div>
                <div class="feature-detail">Complies with India's DPDP Act 2023 & GST 72-month statutory retention rules.</div>
            </div>
        </div>

        <div class="actions-group">
            <a href="/admin" class="btn btn-primary">
                <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect x="3" y="3" width="7" height="7"></rect><rect x="14" y="3" width="7" height="7"></rect><rect x="14" y="14" width="7" height="7"></rect><rect x="3" y="14" width="7" height="7"></rect></svg>
                Management Portal
            </a>
            <a href="/privacy-policy" class="btn btn-outline">
                <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M12 22s8-4 8-10V5l-8-3-8 3v7c0 6 8 10 8 10z"></path></svg>
                Privacy & Data Policy
            </a>
        </div>
    </main>

    <footer>
        <p>© 2026 BeatPilot. Built for Enterprise FMCG & Retail Distribution.</p>
        <p style="margin-top: 0.25rem;">
            Complies with the <a href="/privacy-policy">DPDP Act (2023)</a> • All rights reserved.
        </p>
    </footer>
</body>
</html>
