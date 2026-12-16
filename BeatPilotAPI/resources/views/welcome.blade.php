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
            --primary-orange-dark: #E07B00;
            --accent-yellow: #FFC107;
            --surface-bg: #F5F7FA;
            --text-dark: #0F172A;
            --text-muted: #475569;
            --card-bg: #FFFFFF;
            --border-color: #E2E8F0;
            --success-green: #16A34A;
            --error-red: #DC2626;
        }

        * {
            box-sizing: border-box;
            margin: 0;
            padding: 0;
        }

        body {
            font-family: 'Montserrat', system-ui, -apple-system, sans-serif;
            background:
                radial-gradient(circle at 12% 8%, rgba(21, 70, 176, 0.08) 0%, transparent 42%),
                radial-gradient(circle at 88% 18%, rgba(255, 140, 0, 0.09) 0%, transparent 38%),
                var(--surface-bg);
            color: var(--text-dark);
            min-height: 100vh;
            display: flex;
            flex-direction: column;
            align-items: center;
            padding: 1.5rem 1.25rem 2.5rem;
            -webkit-font-smoothing: antialiased;
        }

        /* Top Navigation */
        .header-top {
            width: 100%;
            max-width: 1180px;
            display: flex;
            justify-content: space-between;
            align-items: center;
            gap: 1rem;
            margin-bottom: 2.25rem;
        }

        .brand-nav-link {
            display: inline-flex;
            align-items: center;
            gap: 0.7rem;
            text-decoration: none;
        }

        .brand-nav-icon {
            height: 42px;
            width: 42px;
            border-radius: 11px;
            box-shadow: 0 6px 14px rgba(10, 45, 107, 0.16);
        }

        .brand-nav-wordmark {
            font-weight: 800;
            color: var(--deep-blue);
            font-size: 1.35rem;
            letter-spacing: -0.03em;
        }

        .header-right {
            display: flex;
            align-items: center;
            gap: 0.75rem;
        }

        .badge-status {
            display: inline-flex;
            align-items: center;
            gap: 0.45rem;
            background: #ECFDF5;
            color: #065F46;
            font-size: 0.72rem;
            font-weight: 700;
            padding: 0.4rem 0.9rem;
            border-radius: 9999px;
            border: 1px solid #A7F3D0;
            letter-spacing: 0.03em;
            white-space: nowrap;
        }

        .status-dot {
            width: 8px;
            height: 8px;
            background-color: #10B981;
            border-radius: 50%;
            box-shadow: 0 0 0 2px rgba(16, 185, 129, 0.22);
            animation: pulse 2s infinite;
        }

        @keyframes pulse {
            0% { transform: scale(0.95); box-shadow: 0 0 0 0 rgba(16, 185, 129, 0.7); }
            70% { transform: scale(1); box-shadow: 0 0 0 6px rgba(16, 185, 129, 0); }
            100% { transform: scale(0.95); box-shadow: 0 0 0 0 rgba(16, 185, 129, 0); }
        }

        /* Hero Wrapper */
        .page-shell {
            width: 100%;
            max-width: 1180px;
            display: flex;
            flex-direction: column;
            gap: 3rem;
        }

        .hero-card {
            background: var(--card-bg);
            border: 1px solid var(--border-color);
            border-radius: 28px;
            padding: 3rem;
            box-shadow:
                0 24px 48px -12px rgba(10, 45, 107, 0.08),
                0 8px 20px -6px rgba(15, 23, 42, 0.04);
            display: grid;
            grid-template-columns: minmax(0, 1.05fr) minmax(0, 0.95fr);
            gap: 3rem;
            align-items: center;
            overflow: hidden;
            position: relative;
        }

        .hero-card::before {
            content: '';
            position: absolute;
            top: -120px;
            right: -90px;
            width: 360px;
            height: 360px;
            border-radius: 50%;
            background: radial-gradient(circle, rgba(21, 70, 176, 0.09) 0%, transparent 70%);
            pointer-events: none;
        }

        .hero-eyebrow {
            display: inline-flex;
            align-items: center;
            gap: 0.5rem;
            padding: 0.4rem 0.9rem;
            border-radius: 999px;
            background: #EBF2FF;
            color: var(--deep-blue);
            border: 1px solid #BFDBFE;
            font-size: 0.75rem;
            font-weight: 700;
            letter-spacing: 0.02em;
            margin-bottom: 1.25rem;
        }

        .hero-eyebrow-tag {
            background: var(--primary-orange);
            color: #FFFFFF;
            padding: 0.15rem 0.5rem;
            border-radius: 999px;
            font-size: 0.68rem;
            font-weight: 800;
        }

        .hero-title {
            font-size: clamp(2rem, 3.3vw, 3rem);
            font-weight: 800;
            line-height: 1.12;
            letter-spacing: -0.03em;
            color: var(--deep-blue);
            margin-bottom: 1.15rem;
        }

        .hero-title span {
            background: linear-gradient(120deg, var(--royal-blue), var(--primary-orange));
            -webkit-background-clip: text;
            background-clip: text;
            color: transparent;
        }

        .hero-description {
            font-size: 0.98rem;
            line-height: 1.65;
            color: var(--text-muted);
            margin-bottom: 1.65rem;
            max-width: 54ch;
        }

        .hero-highlights {
            display: grid;
            grid-template-columns: repeat(2, minmax(0, 1fr));
            gap: 0.75rem 1rem;
            margin-bottom: 2rem;
        }

        .highlight-pill {
            display: flex;
            align-items: center;
            gap: 0.55rem;
            font-size: 0.82rem;
            font-weight: 600;
            color: var(--text-dark);
        }

        .highlight-check {
            width: 22px;
            height: 22px;
            border-radius: 7px;
            background: #EBF2FF;
            color: var(--royal-blue);
            display: inline-flex;
            align-items: center;
            justify-content: center;
            flex-shrink: 0;
            font-size: 0.75rem;
            font-weight: 800;
        }

        .actions-group {
            display: flex;
            gap: 0.85rem;
            flex-wrap: wrap;
        }

        .btn {
            display: inline-flex;
            align-items: center;
            justify-content: center;
            gap: 0.55rem;
            padding: 0.9rem 1.55rem;
            font-size: 0.86rem;
            font-weight: 700;
            border-radius: 12px;
            text-decoration: none;
            transition: all 0.2s ease;
            cursor: pointer;
            border: 1px solid transparent;
            min-height: 46px;
        }

        .btn-primary {
            background: linear-gradient(135deg, var(--deep-blue), var(--royal-blue));
            color: #FFFFFF;
            box-shadow: 0 8px 20px rgba(10, 45, 107, 0.22);
        }

        .btn-primary:hover {
            transform: translateY(-1px);
            box-shadow: 0 12px 24px rgba(10, 45, 107, 0.28);
        }

        .btn-outline {
            background-color: #FFFFFF;
            color: var(--deep-blue);
            border-color: var(--border-color);
        }

        .btn-outline:hover {
            background-color: #F8FAFC;
            border-color: var(--royal-blue);
        }

        /* Mobile Play Store Hero Banner (< 900px) */
        .mobile-playstore-showcase {
            display: none;
            flex-direction: column;
            gap: 0.85rem;
        }

        .playstore-frame {
            position: relative;
            border-radius: 18px;
            overflow: hidden;
            border: 1px solid #CBD5E1;
            background: linear-gradient(135deg, var(--deep-blue), var(--royal-blue));
            box-shadow: 0 16px 32px -8px rgba(10, 45, 107, 0.28);
        }

        .playstore-frame img {
            width: 100%;
            height: auto;
            display: block;
            object-fit: cover;
        }

        .playstore-caption-bar {
            display: flex;
            justify-content: space-between;
            align-items: center;
            gap: 0.75rem;
            padding: 0.7rem 0.95rem;
            background: #0F172A;
            color: #F8FAFC;
            font-size: 0.74rem;
            font-weight: 600;
        }

        .playstore-badge-chip {
            display: inline-flex;
            align-items: center;
            gap: 0.35rem;
            background: rgba(255, 140, 0, 0.16);
            color: #FDBA74;
            border: 1px solid rgba(255, 140, 0, 0.35);
            padding: 0.22rem 0.55rem;
            border-radius: 999px;
            font-size: 0.68rem;
            font-weight: 700;
        }

        .mobile-preview-toggle {
            display: inline-flex;
            align-items: center;
            justify-content: center;
            gap: 0.45rem;
            padding: 0.65rem 1rem;
            border-radius: 10px;
            border: 1px dashed #93C5FD;
            background: #EBF2FF;
            color: var(--deep-blue);
            font-family: inherit;
            font-size: 0.78rem;
            font-weight: 700;
            cursor: pointer;
        }

        /* Desktop Interactive Device Stage */
        .hero-visual-stage {
            display: flex;
            flex-direction: column;
            align-items: center;
            gap: 1rem;
            position: relative;
        }

        .device-screen-tabs {
            display: inline-flex;
            background: #F1F5F9;
            padding: 0.3rem;
            border-radius: 12px;
            border: 1px solid var(--border-color);
            gap: 0.25rem;
            flex-wrap: wrap;
            justify-content: center;
        }

        .screen-tab-btn {
            border: none;
            background: transparent;
            color: var(--text-muted);
            font-family: inherit;
            font-size: 0.74rem;
            font-weight: 700;
            padding: 0.5rem 0.9rem;
            border-radius: 9px;
            cursor: pointer;
            transition: all 0.2s ease;
        }

        .screen-tab-btn.active {
            background: var(--deep-blue);
            color: #FFFFFF;
            box-shadow: 0 4px 10px rgba(10, 45, 107, 0.18);
        }

        .device-deck {
            position: relative;
            width: 100%;
            max-width: 390px;
            display: flex;
            justify-content: center;
            align-items: center;
            padding: 0.5rem 0;
        }

        /* Floating Secondary Metric Card behind phone */
        .floating-stat-card {
            position: absolute;
            left: -28px;
            bottom: 36px;
            z-index: 4;
            background: rgba(255, 255, 255, 0.96);
            backdrop-filter: blur(8px);
            border: 1px solid #E2E8F0;
            border-radius: 14px;
            padding: 0.75rem 0.9rem;
            box-shadow: 0 16px 32px rgba(15, 23, 42, 0.14);
            display: flex;
            align-items: center;
            gap: 0.65rem;
            max-width: 195px;
        }

        .floating-stat-badge {
            width: 34px;
            height: 34px;
            border-radius: 10px;
            background: #FFF7ED;
            color: var(--primary-orange-dark);
            display: flex;
            align-items: center;
            justify-content: center;
            font-weight: 800;
            font-size: 0.85rem;
            flex-shrink: 0;
        }

        .floating-stat-card strong {
            display: block;
            font-size: 0.72rem;
            color: var(--text-dark);
        }

        .floating-stat-card span {
            display: block;
            font-size: 0.64rem;
            color: var(--text-muted);
            margin-top: 2px;
        }

        /* Realistic Phone Mockup */
        .phone-bezel {
            width: 320px;
            background: #0F172A;
            border-radius: 36px;
            padding: 11px;
            box-shadow:
                0 28px 60px -12px rgba(10, 45, 107, 0.35),
                0 0 0 1px rgba(255, 255, 255, 0.1) inset;
            position: relative;
            z-index: 2;
        }

        .phone-screen {
            background: #F5F7FA;
            border-radius: 26px;
            overflow: hidden;
            height: 556px;
            display: flex;
            flex-direction: column;
            position: relative;
        }

        .phone-statusbar {
            background: var(--deep-blue);
            color: rgba(255, 255, 255, 0.92);
            padding: 0.5rem 1rem 0.35rem;
            display: flex;
            justify-content: space-between;
            align-items: center;
            font-size: 0.66rem;
            font-weight: 700;
        }

        .phone-notch {
            width: 72px;
            height: 15px;
            background: #0F172A;
            border-radius: 999px;
        }

        .phone-appbar {
            background: var(--deep-blue);
            color: #FFFFFF;
            padding: 0.55rem 0.95rem 0.75rem;
            display: flex;
            justify-content: space-between;
            align-items: center;
        }

        .phone-appbar-title {
            font-size: 0.84rem;
            font-weight: 700;
            line-height: 1.2;
        }

        .phone-appbar-sub {
            font-size: 0.63rem;
            color: #93C5FD;
            margin-top: 1px;
        }

        .conn-chip {
            font-size: 0.62rem;
            font-weight: 700;
            padding: 0.2rem 0.5rem;
            border-radius: 999px;
            border: 1px solid rgba(255, 255, 255, 0.25);
            background: rgba(255, 255, 255, 0.14);
            color: #FFFFFF;
            cursor: pointer;
            font-family: inherit;
        }

        .conn-chip.offline {
            background: rgba(255, 140, 0, 0.25);
            border-color: rgba(255, 193, 7, 0.55);
            color: #FEF08A;
        }

        .phone-body {
            flex: 1;
            padding: 0.75rem;
            overflow-y: auto;
            display: none;
            flex-direction: column;
            gap: 0.65rem;
        }

        .phone-body.active {
            display: flex;
        }

        /* Screen 1: Executive Order Booking */
        .app-search {
            background: #FFFFFF;
            border: 1px solid #E2E8F0;
            border-radius: 10px;
            padding: 0.48rem 0.7rem;
            font-size: 0.7rem;
            color: #64748B;
            display: flex;
            align-items: center;
            gap: 0.45rem;
        }

        .sku-card {
            background: #FFFFFF;
            border: 1px solid #E2E8F0;
            border-radius: 12px;
            padding: 0.65rem 0.75rem;
            transition: border-color 0.2s ease;
        }

        .sku-card.selected {
            border-color: var(--primary-orange);
            box-shadow: 0 4px 12px rgba(255, 140, 0, 0.1);
        }

        .sku-top {
            display: flex;
            justify-content: space-between;
            align-items: flex-start;
            gap: 0.4rem;
        }

        .sku-name {
            font-size: 0.74rem;
            font-weight: 700;
            color: var(--text-dark);
        }

        .sku-pack {
            display: inline-block;
            margin-top: 3px;
            font-size: 0.6rem;
            font-weight: 700;
            background: #EBF2FF;
            color: var(--royal-blue);
            padding: 0.12rem 0.42rem;
            border-radius: 6px;
        }

        .qty-stepper {
            display: inline-flex;
            align-items: center;
            gap: 0.35rem;
            background: #F8FAFC;
            border: 1px solid #E2E8F0;
            border-radius: 999px;
            padding: 0.15rem;
        }

        .step-btn {
            width: 24px;
            height: 24px;
            border-radius: 50%;
            border: none;
            background: #EBF2FF;
            color: var(--deep-blue);
            font-weight: 800;
            font-size: 0.82rem;
            cursor: pointer;
            display: inline-flex;
            align-items: center;
            justify-content: center;
        }

        .step-btn.plus {
            background: var(--royal-blue);
            color: #FFFFFF;
        }

        .step-val {
            min-width: 22px;
            text-align: center;
            font-size: 0.74rem;
            font-weight: 800;
            color: var(--text-dark);
        }

        .sku-bottom {
            margin-top: 0.5rem;
            display: flex;
            justify-content: space-between;
            align-items: center;
        }

        .sku-total-chip {
            font-size: 0.63rem;
            font-weight: 700;
            background: #FFF7ED;
            color: var(--primary-orange-dark);
            border: 1px solid #FED7AA;
            padding: 0.15rem 0.45rem;
            border-radius: 6px;
        }

        .sticky-checkout {
            margin-top: auto;
            background: #FFFFFF;
            border-top: 1px solid #E2E8F0;
            padding: 0.65rem 0.75rem;
            display: flex;
            justify-content: space-between;
            align-items: center;
            gap: 0.5rem;
            border-radius: 12px;
            box-shadow: 0 -4px 12px rgba(15, 23, 42, 0.04);
        }

        .submit-order-btn {
            background: var(--primary-orange);
            color: #FFFFFF;
            border: none;
            border-radius: 9px;
            padding: 0.5rem 0.85rem;
            font-family: inherit;
            font-size: 0.7rem;
            font-weight: 800;
            cursor: pointer;
            box-shadow: 0 4px 10px rgba(255, 140, 0, 0.28);
        }

        /* Screen 2: Admin Dashboard */
        .welcome-mini-banner {
            background: linear-gradient(135deg, var(--deep-blue), var(--royal-blue));
            color: #FFFFFF;
            border-radius: 12px;
            padding: 0.75rem;
            display: flex;
            justify-content: space-between;
            align-items: center;
        }

        .quarantine-mini-alert {
            background: #FFF7ED;
            border: 1px solid #FDBA74;
            border-radius: 10px;
            padding: 0.55rem 0.65rem;
            display: flex;
            align-items: center;
            gap: 0.5rem;
            cursor: pointer;
        }

        .q-badge-count {
            width: 24px;
            height: 24px;
            border-radius: 50%;
            background: var(--primary-orange);
            color: #FFFFFF;
            font-size: 0.7rem;
            font-weight: 800;
            display: flex;
            align-items: center;
            justify-content: center;
            flex-shrink: 0;
        }

        .kpi-mini-grid {
            display: grid;
            grid-template-columns: repeat(2, 1fr);
            gap: 0.5rem;
        }

        .kpi-mini-card {
            background: #FFFFFF;
            border: 1px solid #E2E8F0;
            border-radius: 10px;
            padding: 0.55rem 0.65rem;
        }

        .kpi-mini-card > span {
            font-size: 0.6rem;
            color: #64748B;
            font-weight: 600;
            display: block;
            margin-bottom: 2px;
        }

        .kpi-mini-card > strong {
            font-size: 0.95rem;
            color: var(--deep-blue);
            font-weight: 800;
        }

        .chart-mini-box {
            background: #FFFFFF;
            border: 1px solid #E2E8F0;
            border-radius: 12px;
            padding: 0.65rem 0.7rem;
        }

        .chart-header {
            display: flex;
            justify-content: space-between;
            align-items: center;
            margin-bottom: 0.65rem;
        }

        .period-pills {
            display: flex;
            gap: 0.25rem;
            background: #F1F5F9;
            padding: 2px;
            border-radius: 7px;
        }

        .period-pill {
            border: none;
            background: transparent;
            font-family: inherit;
            font-size: 0.58rem;
            font-weight: 700;
            color: #64748B;
            padding: 0.2rem 0.42rem;
            border-radius: 5px;
            cursor: pointer;
        }

        .period-pill.active {
            background: var(--deep-blue);
            color: #FFFFFF;
        }

        .bars-row {
            height: 84px;
            display: flex;
            align-items: flex-end;
            justify-content: space-between;
            gap: 0.35rem;
            padding-top: 0.35rem;
        }

        .bar-col {
            flex: 1;
            display: flex;
            flex-direction: column;
            align-items: center;
            gap: 0.25rem;
            height: 100%;
            justify-content: flex-end;
        }

        .bar-fill {
            width: 100%;
            max-width: 20px;
            border-radius: 5px 5px 2px 2px;
            background: linear-gradient(180deg, var(--royal-blue), var(--deep-blue));
            transition: height 0.35s ease;
        }

        .bar-fill.orange {
            background: linear-gradient(180deg, var(--accent-yellow), var(--primary-orange));
        }

        .bar-day {
            font-size: 0.55rem;
            font-weight: 700;
            color: #64748B;
        }

        /* Screen 3: Notifications & Quarantine */
        .notif-mini-card {
            background: #FFFFFF;
            border: 1px solid #E2E8F0;
            border-radius: 12px;
            padding: 0.65rem;
            display: flex;
            flex-direction: column;
            gap: 0.4rem;
        }

        .notif-mini-card.amber {
            background: #FFFBEB;
            border-color: #FCD34D;
        }

        .notif-tag {
            display: inline-block;
            font-size: 0.56rem;
            font-weight: 800;
            padding: 0.14rem 0.42rem;
            border-radius: 999px;
            text-transform: uppercase;
        }

        .notif-tag.green { background: #DCFCE7; color: #166534; }
        .notif-tag.amber { background: #FFEDD5; color: #9A3412; }
        .notif-tag.red { background: #FEE2E2; color: #991B1B; }

        .mini-action-row {
            display: flex;
            gap: 0.4rem;
            margin-top: 0.2rem;
        }

        .mini-btn {
            flex: 1;
            border: none;
            border-radius: 7px;
            padding: 0.36rem;
            font-family: inherit;
            font-size: 0.64rem;
            font-weight: 700;
            cursor: pointer;
        }

        .mini-btn.approve { background: var(--success-green); color: #FFFFFF; }
        .mini-btn.discard { background: #FEE2E2; color: var(--error-red); }

        .phone-bottom-nav {
            background: #FFFFFF;
            border-top: 1px solid #E2E8F0;
            padding: 0.45rem 0.6rem;
            display: flex;
            justify-content: space-around;
            font-size: 0.56rem;
            font-weight: 700;
            color: #64748B;
        }

        .phone-bottom-nav span.active {
            color: var(--royal-blue);
        }

        .phone-toast {
            position: absolute;
            left: 0.75rem;
            right: 0.75rem;
            bottom: 3rem;
            background: #0F172A;
            color: #FFFFFF;
            padding: 0.5rem 0.75rem;
            border-radius: 10px;
            font-size: 0.66rem;
            font-weight: 600;
            text-align: center;
            opacity: 0;
            transform: translateY(8px);
            pointer-events: none;
            transition: all 0.25s ease;
            z-index: 10;
        }

        .phone-toast.show {
            opacity: 1;
            transform: translateY(0);
        }

        /* Bottom Capabilities Grid */
        .feature-grid {
            display: grid;
            grid-template-columns: repeat(4, minmax(0, 1fr));
            gap: 1.1rem;
        }

        .feature-box {
            background: var(--card-bg);
            border: 1px solid var(--border-color);
            border-radius: 18px;
            padding: 1.35rem;
            box-shadow: 0 8px 18px -6px rgba(10, 45, 107, 0.05);
        }

        .feature-icon-chip {
            width: 38px;
            height: 38px;
            border-radius: 10px;
            background: #EBF2FF;
            color: var(--royal-blue);
            display: inline-flex;
            align-items: center;
            justify-content: center;
            font-size: 1.1rem;
            margin-bottom: 0.85rem;
        }

        .feature-title {
            font-size: 0.9rem;
            font-weight: 700;
            color: var(--deep-blue);
            margin-bottom: 0.4rem;
        }

        .feature-detail {
            font-size: 0.8rem;
            color: var(--text-muted);
            line-height: 1.5;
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

        @media (max-width: 1024px) {
            .hero-card {
                padding: 2.25rem;
                gap: 2rem;
            }
            .feature-grid {
                grid-template-columns: repeat(2, minmax(0, 1fr));
            }
        }

        /* Mobile Breakpoint: Show Play Store Banner Image cleanly on mobile */
        @media (max-width: 899px) {
            .hero-card {
                grid-template-columns: 1fr;
                padding: 1.75rem 1.35rem;
                gap: 1.5rem;
                border-radius: 22px;
            }
            .hero-highlights {
                grid-template-columns: 1fr;
                margin-bottom: 1.4rem;
            }
            .mobile-playstore-showcase {
                display: flex;
            }
            .hero-visual-stage {
                display: none;
            }
            .hero-visual-stage.mobile-expanded {
                display: flex;
                margin-top: 0.5rem;
            }
            .floating-stat-card {
                display: none;
            }
            .actions-group {
                flex-direction: column;
            }
            .btn {
                width: 100%;
            }
        }

        @media (max-width: 540px) {
            .header-top {
                margin-bottom: 1.25rem;
            }
            .badge-status span:last-child {
                font-size: 0.64rem;
            }
            .feature-grid {
                grid-template-columns: 1fr;
            }
        }
    </style>
</head>
<body>
    <header class="header-top">
        <a href="/" class="brand-nav-link">
            <img src="{{ asset('images/beatpilot_icon.png') }}" alt="BeatPilot Icon" class="brand-nav-icon">
            <span class="brand-nav-wordmark">BeatPilot</span>
        </a>
        <div class="header-right">
            <div class="badge-status">
                <span class="status-dot"></span>
                <span>SYSTEM OPERATIONAL</span>
            </div>
        </div>
    </header>

    <main class="page-shell">
        <section class="hero-card" aria-label="BeatPilot Platform Overview">
            <div>
                <div class="hero-eyebrow">
                    <span class="hero-eyebrow-tag">v1.1.0</span>
                    <span>Offline-First B2B Sales &amp; Booking</span>
                </div>

                <h1 class="hero-title">
                    Field Orders That Never Stop. <span>Sync Without Limits.</span>
                </h1>

                <p class="hero-description">
                    Built for FMCG &amp; retail distributors operating across low-network routes. Field executives book orders offline with AES-256 encrypted storage while Head Office monitors live KPIs, push notifications, and quarantined staff rescues in real time.
                </p>

                <div class="hero-highlights">
                    <div class="highlight-pill">
                        <span class="highlight-check">✓</span>
                        <span>Zero-Internet Order Booking</span>
                    </div>
                    <div class="highlight-pill">
                        <span class="highlight-check">✓</span>
                        <span>Multi-FY DB Partitioning</span>
                    </div>
                    <div class="highlight-pill">
                        <span class="highlight-check">✓</span>
                        <span>FCM Push Popups &amp; Quarantine</span>
                    </div>
                    <div class="highlight-pill">
                        <span class="highlight-check">✓</span>
                        <span>DPDP Act 2023 Hardened</span>
                    </div>
                </div>

                <!-- Mobile View: Dedicated Google Play Store Feature Graphic Hero -->
                <div class="mobile-playstore-showcase" style="margin-bottom: 1.4rem;">
                    <div class="playstore-frame">
                        <img src="{{ asset('images/beatpilot_playstore_hero.png') }}" alt="BeatPilot Mobile App Play Store Preview Banner">
                        <div class="playstore-caption-bar">
                            <span>BeatPilot Mobile for Android</span>
                            <span class="playstore-badge-chip">Offline-Ready v1.1.0</span>
                        </div>
                    </div>
                    <button type="button" id="toggleMobileDemoBtn" class="mobile-preview-toggle">
                        <span>📱</span>
                        <span>Try Interactive Screen Preview</span>
                    </button>
                </div>

                <div class="actions-group">
                    <a href="/admin" class="btn btn-primary">
                        <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect x="3" y="3" width="7" height="7"></rect><rect x="14" y="3" width="7" height="7"></rect><rect x="14" y="14" width="7" height="7"></rect><rect x="3" y="14" width="7" height="7"></rect></svg>
                        Management Portal
                    </a>
                    <a href="/privacy-policy" class="btn btn-outline">
                        <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M12 22s8-4 8-10V5l-8-3-8 3v7c0 6 8 10 8 10z"></path></svg>
                        Privacy &amp; Data Policy
                    </a>
                </div>
            </div>

            <!-- Laptop/Desktop Interactive HTML/CSS Live Device Stage -->
            <div class="hero-visual-stage" id="interactiveStage">
                <div class="device-screen-tabs" role="tablist" aria-label="BeatPilot App Screens">
                    <button type="button" class="screen-tab-btn active" data-tab="booking" role="tab" aria-selected="true">Field Booking</button>
                    <button type="button" class="screen-tab-btn" data-tab="dashboard" role="tab" aria-selected="false">Admin Analytics</button>
                    <button type="button" class="screen-tab-btn" data-tab="alerts" role="tab" aria-selected="false">Alerts &amp; Quarantine</button>
                </div>

                <div class="device-deck">
                    <div class="floating-stat-card" id="floatingBadge">
                        <div class="floating-stat-badge">⚡</div>
                        <div>
                            <strong>Auto Outbox Sync</strong>
                            <span>Idempotent <code>op_id</code> replay safe</span>
                        </div>
                    </div>

                    <div class="phone-bezel">
                        <div class="phone-screen">
                            <div class="phone-statusbar">
                                <span>12:08</span>
                                <span class="phone-notch"></span>
                                <span id="phoneSignalLabel">5G • 94%</span>
                            </div>

                            <div class="phone-appbar">
                                <div>
                                    <div class="phone-appbar-title" id="phoneHeaderTitle">Demo General Store</div>
                                    <div class="phone-appbar-sub" id="phoneHeaderSub">North Market Beat • Sector 1</div>
                                </div>
                                <button type="button" class="conn-chip" id="toggleNetworkChip" title="Toggle Offline Simulation">Online</button>
                            </div>

                            <!-- Tab 1: Executive Offline Booking -->
                            <div class="phone-body active" id="tab-booking">
                                <div class="app-search">
                                    <span>🔍</span>
                                    <span>Search products by name...</span>
                                </div>

                                <div class="sku-card selected">
                                    <div class="sku-top">
                                        <div>
                                            <div class="sku-name">Yellow Wash Bar 150g</div>
                                            <span class="sku-pack">1 Box = 48 Nos</span>
                                        </div>
                                        <div class="qty-stepper">
                                            <button type="button" class="step-btn" data-sku="soap" data-delta="-1">−</button>
                                            <span class="step-val" id="qty-soap">2</span>
                                            <button type="button" class="step-btn plus" data-sku="soap" data-delta="1">+</button>
                                        </div>
                                    </div>
                                    <div class="sku-bottom">
                                        <span class="sku-total-chip" id="summary-soap">2 Box (96 Nos)</span>
                                        <span style="font-size: 0.6rem; color: #1546B0; font-weight: 700;">Loose supported</span>
                                    </div>
                                </div>

                                <div class="sku-card selected">
                                    <div class="sku-top">
                                        <div>
                                            <div class="sku-name">Classic Cream Biscuit</div>
                                            <span class="sku-pack">1 Carton = 24 Pkts</span>
                                        </div>
                                        <div class="qty-stepper">
                                            <button type="button" class="step-btn" data-sku="biscuit" data-delta="-1">−</button>
                                            <span class="step-val" id="qty-biscuit">1</span>
                                            <button type="button" class="step-btn plus" data-sku="biscuit" data-delta="1">+</button>
                                        </div>
                                    </div>
                                    <div class="sku-bottom">
                                        <span class="sku-total-chip" id="summary-biscuit">1 Carton (24 Pkts)</span>
                                        <span style="font-size: 0.6rem; color: #16A34A; font-weight: 700;">Offline cached ✓</span>
                                    </div>
                                </div>

                                <div class="sticky-checkout">
                                    <div>
                                        <div style="font-size: 0.62rem; color: #64748B; font-weight: 600;" id="checkoutItemsCount">2 products selected</div>
                                        <div style="font-size: 0.78rem; color: #0A2D6B; font-weight: 800;" id="checkoutUnitsTotal">120 total units</div>
                                    </div>
                                    <button type="button" class="submit-order-btn" id="submitOrderDemoBtn">Submit Order</button>
                                </div>
                            </div>

                            <!-- Tab 2: Admin Dashboard Analytics -->
                            <div class="phone-body" id="tab-dashboard">
                                <div class="welcome-mini-banner">
                                    <div>
                                        <div style="font-size: 0.62rem; color: #93C5FD; font-weight: 600;">Demo Distributors</div>
                                        <div style="font-size: 0.82rem; font-weight: 800;">Head Office Portal</div>
                                    </div>
                                    <span style="background: rgba(255,140,0,0.22); color: #FDBA74; font-size: 0.6rem; font-weight: 800; padding: 0.2rem 0.45rem; border-radius: 999px;">FY 2026-27</span>
                                </div>

                                <div class="quarantine-mini-alert" id="jumpToQuarantineBtn">
                                    <div class="q-badge-count" id="miniQuarantineBadge">1</div>
                                    <div style="flex: 1;">
                                        <div style="font-size: 0.68rem; font-weight: 800; color: #9A3412;">Quarantined Order Review</div>
                                        <div style="font-size: 0.6rem; color: #78350F;">Deactivated executive rescue waiting</div>
                                    </div>
                                    <span style="color: #9A3412; font-weight: 800;">›</span>
                                </div>

                                <div class="kpi-mini-grid">
                                    <div class="kpi-mini-card">
                                        <span>Orders (<span id="kpiPeriodLabel">Week</span>)</span>
                                        <strong id="kpiOrdersVal">148</strong>
                                    </div>
                                    <div class="kpi-mini-card">
                                        <span>Total Units</span>
                                        <strong id="kpiUnitsVal" style="color: #FF8C00;">3,840</strong>
                                    </div>
                                </div>

                                <div class="chart-mini-box">
                                    <div class="chart-header">
                                        <span style="font-size: 0.68rem; font-weight: 800; color: #0A2D6B;">Order Volume</span>
                                        <div class="period-pills">
                                            <button type="button" class="period-pill" data-period="today">Today</button>
                                            <button type="button" class="period-pill active" data-period="week">Week</button>
                                            <button type="button" class="period-pill" data-period="month">Month</button>
                                        </div>
                                    </div>
                                    <div class="bars-row" id="demoChartBars">
                                        <div class="bar-col"><div class="bar-fill" style="height: 46%;"></div><span class="bar-day">Mon</span></div>
                                        <div class="bar-col"><div class="bar-fill" style="height: 68%;"></div><span class="bar-day">Tue</span></div>
                                        <div class="bar-col"><div class="bar-fill orange" style="height: 92%;"></div><span class="bar-day">Wed</span></div>
                                        <div class="bar-col"><div class="bar-fill" style="height: 60%;"></div><span class="bar-day">Thu</span></div>
                                        <div class="bar-col"><div class="bar-fill orange" style="height: 82%;"></div><span class="bar-day">Fri</span></div>
                                        <div class="bar-col"><div class="bar-fill" style="height: 74%;"></div><span class="bar-day">Sat</span></div>
                                    </div>
                                </div>
                            </div>

                            <!-- Tab 3: Alerts & Option B Quarantine -->
                            <div class="phone-body" id="tab-alerts">
                                <div class="notif-mini-card amber" id="quarantineReviewCard">
                                    <div style="display: flex; justify-content: space-between; align-items: center;">
                                        <span class="notif-tag amber">booking.quarantined</span>
                                        <span style="font-size: 0.58rem; color: #64748B;">Just now</span>
                                    </div>
                                    <div style="font-size: 0.72rem; font-weight: 800; color: #0F172A;">Offline Order Rescued (#Q-0014)</div>
                                    <div style="font-size: 0.62rem; color: #475569; line-height: 1.4;">Captured before exec deactivation • Shree Mart (48 Units). Approve to include in reports.</div>
                                    <div class="mini-action-row">
                                        <button type="button" class="mini-btn discard" data-qdecision="discard">Discard</button>
                                        <button type="button" class="mini-btn approve" data-qdecision="approve">Approve Order</button>
                                    </div>
                                </div>

                                <div class="notif-mini-card">
                                    <div style="display: flex; justify-content: space-between; align-items: center;">
                                        <span class="notif-tag green">booking.created</span>
                                        <span style="font-size: 0.58rem; color: #64748B;">4m ago</span>
                                    </div>
                                    <div style="font-size: 0.7rem; font-weight: 700; color: #0F172A;">New Order • Ganesh Provision</div>
                                    <div style="font-size: 0.62rem; color: #64748B;">BB-2627-0148 synced from West Beat • 120 units</div>
                                </div>

                                <div class="notif-mini-card">
                                    <div style="display: flex; justify-content: space-between; align-items: center;">
                                        <span class="notif-tag red">booking.cancelled</span>
                                        <span style="font-size: 0.58rem; color: #64748B;">22m ago</span>
                                    </div>
                                    <div style="font-size: 0.7rem; font-weight: 700; color: #0F172A;">Order Cancelled • Patel Stores</div>
                                    <div style="font-size: 0.62rem; color: #64748B;">Cleared cleanly from Executive &amp; Admin lists.</div>
                                </div>
                            </div>

                            <div class="phone-toast" id="phoneToast"></div>

                            <div class="phone-bottom-nav">
                                <span class="active" id="navHome">Home</span>
                                <span id="navBook">Book</span>
                                <span id="navSync">Sync ✓</span>
                                <span id="navAlerts">Alerts</span>
                            </div>
                        </div>
                    </div>
                </div>
            </div>
        </section>

        <section class="feature-grid" aria-label="Core Platform Capabilities">
            <article class="feature-box">
                <div class="feature-icon-chip">⚡</div>
                <h2 class="feature-title">Synchronization Engine</h2>
                <p class="feature-detail">Idempotent batch ingestion for AES-256 encrypted mobile field sales teams with automatic data-epoch cache recovery.</p>
            </article>

            <article class="feature-box">
                <div class="feature-icon-chip">🛡️</div>
                <h2 class="feature-title">Multi-Tenant Architecture</h2>
                <p class="feature-detail">Strict vendor isolation with dynamic Financial Year partitioning and instant Force Logout session enforcement.</p>
            </article>

            <article class="feature-box">
                <div class="feature-icon-chip">🔔</div>
                <h2 class="feature-title">Push &amp; Quarantine Rescue</h2>
                <p class="feature-detail">FCM HTTP v1 alerts deliver live popups even when closed, while Option B Quarantine safeguards pre-removal offline orders.</p>
            </article>

            <article class="feature-box">
                <div class="feature-icon-chip">⚖️</div>
                <h2 class="feature-title">Statutory Compliance</h2>
                <p class="feature-detail">Built for India's DPDP Act (2023) data portability &amp; erasure alongside GST 72-month retention rules.</p>
            </article>
        </section>
    </main>

    <footer>
        <p>© 2026 BeatPilot. Built for Enterprise FMCG &amp; Retail Distribution.</p>
        <p style="margin-top: 0.3rem;">
            Complies with the <a href="/privacy-policy">DPDP Act (2023)</a> • <a href="/admin">Head Office Portal</a> • All rights reserved.
        </p>
    </footer>

    <script>
        (function () {
            const tabButtons = document.querySelectorAll('.screen-tab-btn');
            const bodies = {
                booking: document.getElementById('tab-booking'),
                dashboard: document.getElementById('tab-dashboard'),
                alerts: document.getElementById('tab-alerts')
            };
            const headerTitle = document.getElementById('phoneHeaderTitle');
            const headerSub = document.getElementById('phoneHeaderSub');
            const toastEl = document.getElementById('phoneToast');
            const connChip = document.getElementById('toggleNetworkChip');
            const signalLabel = document.getElementById('phoneSignalLabel');
            const floatingBadge = document.getElementById('floatingBadge');

            let isOffline = false;
            let toastTimer = null;
            const quantities = { soap: 2, biscuit: 1 };
            const packs = {
                soap: { unit: 'Box', loose: 'Nos', size: 48 },
                biscuit: { unit: 'Carton', loose: 'Pkts', size: 24 }
            };

            function showToast(msg) {
                toastEl.textContent = msg;
                toastEl.classList.add('show');
                clearTimeout(toastTimer);
                toastTimer = setTimeout(() => toastEl.classList.remove('show'), 2300);
            }

            function switchTab(tab) {
                tabButtons.forEach((btn) => {
                    const active = btn.dataset.tab === tab;
                    btn.classList.toggle('active', active);
                    btn.setAttribute('aria-selected', String(active));
                });
                Object.keys(bodies).forEach((k) => {
                    bodies[k].classList.toggle('active', k === tab);
                });

                if (tab === 'booking') {
                    headerTitle.textContent = 'Ganesh Provision';
                    headerSub.textContent = 'Kallyabid Beat • Market Area';
                    floatingBadge.innerHTML = '<div class="floating-stat-badge">⚡</div><div><strong>Offline Outbox Ready</strong><span>Book orders with zero signal</span></div>';
                } else if (tab === 'dashboard') {
                    headerTitle.textContent = 'BeatPilot Enterprise';
                    headerSub.textContent = 'Admin Analytics & Staff Control';
                    floatingBadge.innerHTML = '<div class="floating-stat-badge">📊</div><div><strong>Live FY Metrics</strong><span>Instant Beat &amp; SKU insights</span></div>';
                } else {
                    headerTitle.textContent = 'Alerts & Quarantine';
                    headerSub.textContent = 'FCM v1 Push & Option B Rescue';
                    floatingBadge.innerHTML = '<div class="floating-stat-badge">🛡️</div><div><strong>Quarantine Guard</strong><span>Zero lost orders on deactivation</span></div>';
                }
            }

            tabButtons.forEach((btn) => {
                btn.addEventListener('click', () => switchTab(btn.dataset.tab));
            });

            connChip.addEventListener('click', () => {
                isOffline = !isOffline;
                connChip.textContent = isOffline ? 'Offline' : 'Online';
                connChip.classList.toggle('offline', isOffline);
                signalLabel.textContent = isOffline ? 'No Signal • 94%' : '5G • 94%';
                showToast(isOffline ? 'Offline mode: Master catalog cached locally.' : 'Online: Pending outbox auto-syncs.');
            });

            function updateOrderTotals() {
                let count = 0;
                let units = 0;
                Object.keys(quantities).forEach((sku) => {
                    const q = quantities[sku];
                    const info = packs[sku];
                    document.getElementById('qty-' + sku).textContent = q;
                    const u = q * info.size;
                    document.getElementById('summary-' + sku).textContent =
                        q > 0 ? `${q} ${info.unit} (${u} ${info.loose})` : `0 ${info.unit}`;
                    if (q > 0) {
                        count++;
                        units += u;
                    }
                });
                document.getElementById('checkoutItemsCount').textContent = `${count} product${count === 1 ? '' : 's'} selected`;
                document.getElementById('checkoutUnitsTotal').textContent = `${units} total units`;
            }

            document.querySelectorAll('.step-btn').forEach((btn) => {
                btn.addEventListener('click', () => {
                    const sku = btn.dataset.sku;
                    const delta = parseInt(btn.dataset.delta, 10);
                    quantities[sku] = Math.max(0, Math.min(99, quantities[sku] + delta));
                    updateOrderTotals();
                });
            });

            document.getElementById('submitOrderDemoBtn').addEventListener('click', () => {
                if (quantities.soap === 0 && quantities.biscuit === 0) {
                    showToast('Select at least 1 product to submit.');
                    return;
                }
                showToast(isOffline
                    ? 'Saved offline! Queued safely in local Outbox.'
                    : 'Order #BB-2627-0149 synced & Admin notified!');
            });

            const periodData = {
                today: { label: 'Today', orders: '26', units: '640', bars: [35, 58, 72, 48, 86, 62] },
                week: { label: 'Week', orders: '148', units: '3,840', bars: [46, 68, 92, 60, 82, 74] },
                month: { label: 'Month', orders: '612', units: '15,920', bars: [62, 75, 88, 95, 79, 90] }
            };

            document.querySelectorAll('.period-pill').forEach((pill) => {
                pill.addEventListener('click', () => {
                    const p = pill.dataset.period;
                    document.querySelectorAll('.period-pill').forEach((x) => x.classList.toggle('active', x === pill));
                    const d = periodData[p];
                    document.getElementById('kpiPeriodLabel').textContent = d.label;
                    document.getElementById('kpiOrdersVal').textContent = d.orders;
                    document.getElementById('kpiUnitsVal').textContent = d.units;
                    const bars = document.querySelectorAll('#demoChartBars .bar-fill');
                    bars.forEach((bar, i) => {
                        bar.style.height = (d.bars[i] || 50) + '%';
                    });
                });
            });

            document.getElementById('jumpToQuarantineBtn').addEventListener('click', () => {
                switchTab('alerts');
            });

            document.querySelectorAll('[data-qdecision]').forEach((btn) => {
                btn.addEventListener('click', () => {
                    const approved = btn.dataset.qdecision === 'approve';
                    const card = document.getElementById('quarantineReviewCard');
                    card.classList.remove('amber');
                    card.innerHTML = approved
                        ? '<div style="font-size:0.7rem;font-weight:700;color:#166534;">✓ #Q-0014 Approved into Active Bookings &amp; Daily Summaries updated.</div>'
                        : '<div style="font-size:0.7rem;font-weight:700;color:#991B1B;">✕ #Q-0014 Discarded and excluded from reports.</div>';
                    document.getElementById('miniQuarantineBadge').textContent = '0';
                    showToast(approved ? 'Quarantined order approved!' : 'Quarantined order discarded.');
                });
            });

            const toggleMobileBtn = document.getElementById('toggleMobileDemoBtn');
            const stage = document.getElementById('interactiveStage');
            if (toggleMobileBtn) {
                toggleMobileBtn.addEventListener('click', () => {
                    const expanded = stage.classList.toggle('mobile-expanded');
                    toggleMobileBtn.querySelector('span:last-child').textContent = expanded
                        ? 'Hide Interactive Preview'
                        : 'Try Interactive Screen Preview';
                });
            }
        })();
    </script>
</body>
</html>
