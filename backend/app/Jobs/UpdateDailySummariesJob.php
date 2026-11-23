<?php

namespace App\Jobs;

use Illuminate\Bus\Queueable;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Foundation\Bus\Dispatchable;
use Illuminate\Queue\InteractsWithQueue;
use Illuminate\Queue\SerializesModels;
use Illuminate\Support\Facades\DB;

class UpdateDailySummariesJob implements ShouldQueue
{
    use Dispatchable, InteractsWithQueue, Queueable, SerializesModels;

    public function __construct(
        public string $tenantId,
        public string $summaryDate,
        public string $beatId,
        public string $userId,
        public string $action,
        public array $payload = []
    ) {}

    public function handle(): void
    {
        $db = DB::connection('master');

        if ($this->action === 'create') {
            $totalQty = (int) ($this->payload['total_qty'] ?? 0);
            $items = $this->payload['items'] ?? [];

            // Beat summary
            $db->statement("
                INSERT INTO summary_beat_daily (tenant_id, summary_date, beat_id, bookings, qty, cancelled)
                VALUES (?, ?, ?, 1, ?, 0)
                ON DUPLICATE KEY UPDATE bookings = bookings + 1, qty = qty + VALUES(qty)
            ", [$this->tenantId, $this->summaryDate, $this->beatId, $totalQty]);

            // User summary
            $db->statement("
                INSERT INTO summary_user_daily (tenant_id, summary_date, user_id, bookings, qty, cancelled)
                VALUES (?, ?, ?, 1, ?, 0)
                ON DUPLICATE KEY UPDATE bookings = bookings + 1, qty = qty + VALUES(qty)
            ", [$this->tenantId, $this->summaryDate, $this->userId, $totalQty]);

            // Product summaries
            foreach ($items as $item) {
                $productId = $item['product_id'];
                $qty = (int) ($item['quantity'] ?? $item['qty'] ?? 0);

                $db->statement("
                    INSERT INTO summary_product_daily (tenant_id, summary_date, product_id, bookings, qty)
                    VALUES (?, ?, ?, 1, ?)
                    ON DUPLICATE KEY UPDATE bookings = bookings + 1, qty = qty + VALUES(qty)
                ", [$this->tenantId, $this->summaryDate, $productId, $qty]);
            }
        } elseif ($this->action === 'edit') {
            $qtyDelta = (int) ($this->payload['qty_delta'] ?? 0);
            $productDeltas = $this->payload['product_deltas'] ?? [];

            if ($qtyDelta !== 0) {
                $db->statement("
                    UPDATE summary_beat_daily
                    SET qty = GREATEST(0, CAST(qty AS SIGNED) + ?)
                    WHERE tenant_id = ? AND summary_date = ? AND beat_id = ?
                ", [$qtyDelta, $this->tenantId, $this->summaryDate, $this->beatId]);

                $db->statement("
                    UPDATE summary_user_daily
                    SET qty = GREATEST(0, CAST(qty AS SIGNED) + ?)
                    WHERE tenant_id = ? AND summary_date = ? AND user_id = ?
                ", [$qtyDelta, $this->tenantId, $this->summaryDate, $this->userId]);
            }

            foreach ($productDeltas as $productId => $pDelta) {
                $db->statement("
                    UPDATE summary_product_daily
                    SET qty = GREATEST(0, CAST(qty AS SIGNED) + ?)
                    WHERE tenant_id = ? AND summary_date = ? AND product_id = ?
                ", [$pDelta, $this->tenantId, $this->summaryDate, $productId]);
            }
        } elseif ($this->action === 'cancel') {
            $totalQty = (int) ($this->payload['total_qty'] ?? 0);
            $items = $this->payload['items'] ?? [];

            // Beat summary
            $db->statement("
                UPDATE summary_beat_daily
                SET cancelled = cancelled + 1, qty = GREATEST(0, CAST(qty AS SIGNED) - ?)
                WHERE tenant_id = ? AND summary_date = ? AND beat_id = ?
            ", [$totalQty, $this->tenantId, $this->summaryDate, $this->beatId]);

            // User summary
            $db->statement("
                UPDATE summary_user_daily
                SET cancelled = cancelled + 1, qty = GREATEST(0, CAST(qty AS SIGNED) - ?)
                WHERE tenant_id = ? AND summary_date = ? AND user_id = ?
            ", [$totalQty, $this->tenantId, $this->summaryDate, $this->userId]);

            // Product summaries
            foreach ($items as $item) {
                $productId = $item['product_id'];
                $qty = (int) ($item['quantity'] ?? $item['qty'] ?? 0);

                $db->statement("
                    UPDATE summary_product_daily
                    SET bookings = GREATEST(0, CAST(bookings AS SIGNED) - 1),
                        qty = GREATEST(0, CAST(qty AS SIGNED) - ?)
                    WHERE tenant_id = ? AND summary_date = ? AND product_id = ?
                ", [$qty, $this->tenantId, $this->summaryDate, $productId]);
            }
        }
    }
}
