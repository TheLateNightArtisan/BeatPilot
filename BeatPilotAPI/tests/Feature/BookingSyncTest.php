<?php

namespace Tests\Feature;

use App\Models\Party;
use App\Models\Product;
use App\Models\Tenant;
use App\Models\User;
use Illuminate\Foundation\Testing\DatabaseTransactions;
use Illuminate\Support\Str;
use Tests\TestCase;

class BookingSyncTest extends TestCase
{
    use DatabaseTransactions;

    protected function getExecutiveToken(): string
    {
        $response = $this->postJson('/api/v1/auth/login', [
            'username' => 'demo_exec',
            'password' => 'password',
            'device_uid' => 'exec-device-001',
        ]);

        return (string) $response->json('data.token');
    }

    protected function getManagerToken(): string
    {
        $response = $this->postJson('/api/v1/auth/login', [
            'username' => 'demo_manager',
            'password' => 'password',
            'device_uid' => 'manager-device-001',
        ]);

        return (string) $response->json('data.token');
    }

    protected function getTenantId(): string
    {
        return (string) User::withoutTenantScope()->where('username', 'demo_exec')->value('tenant_id');
    }

    public function test_push_booking_create_assigns_sequential_number_and_locks_products(): void
    {
        $token = $this->getExecutiveToken();
        $tenantId = $this->getTenantId();
        $party = Party::withoutTenantScope()->where('tenant_id', $tenantId)->first();
        $products = Product::withoutTenantScope()->where('tenant_id', $tenantId)->take(2)->get();
        $this->assertCount(2, $products);

        $opId = (string) Str::uuid();
        $bookingId = (string) Str::uuid();

        $pushResponse = $this->withHeader('Authorization', 'Bearer ' . $token)
            ->withHeader('X-Device-Id', 'exec-device-001')
            ->postJson('/api/v1/sync/push', [
                'ops' => [
                    [
                        'op_id' => $opId,
                        'type' => 'booking.create',
                        'booking_id' => $bookingId,
                        'device_created_at' => '2026-06-15T10:00:00.000000Z',
                        'payload' => [
                            'party_id' => $party->id,
                            'remarks' => 'Urgent morning delivery',
                            'items' => [
                                [
                                    'item_id' => (string) Str::uuid(),
                                    'product_id' => $products[0]->id,
                                    'quantity' => 10,
                                ],
                                [
                                    'item_id' => (string) Str::uuid(),
                                    'product_id' => $products[1]->id,
                                    'quantity' => 5,
                                ],
                            ],
                        ],
                    ],
                ],
            ]);

        $pushResponse->assertStatus(200)
            ->assertJsonPath('data.results.0.status', 'applied')
            ->assertJsonPath('data.results.0.booking_id', $bookingId)
            ->assertJsonPath('data.results.0.version', 1);

        $bookingNo = $pushResponse->json('data.results.0.booking_no');
        $this->assertStringStartsWith('BB-2627-', $bookingNo);

        // Verify products are now marked has_bookings = true
        $this->assertTrue($products[0]->fresh()->has_bookings);
        $this->assertTrue($products[1]->fresh()->has_bookings);
    }

    public function test_push_duplicate_op_id_is_idempotent(): void
    {
        $token = $this->getExecutiveToken();
        $tenantId = $this->getTenantId();
        $party = Party::withoutTenantScope()->where('tenant_id', $tenantId)->first();
        $product = Product::withoutTenantScope()->where('tenant_id', $tenantId)->first();

        $opId = (string) Str::uuid();
        $bookingId = (string) Str::uuid();

        $op = [
            'op_id' => $opId,
            'type' => 'booking.create',
            'booking_id' => $bookingId,
            'device_created_at' => '2026-06-15T10:00:00.000000Z',
            'payload' => [
                'party_id' => $party->id,
                'items' => [
                    [
                        'product_id' => $product->id,
                        'quantity' => 3,
                    ],
                ],
            ],
        ];

        // First attempt -> applied
        $firstResponse = $this->withHeader('Authorization', 'Bearer ' . $token)
            ->postJson('/api/v1/sync/push', ['ops' => [$op]]);
        $firstResponse->assertStatus(200)
            ->assertJsonPath('data.results.0.status', 'applied');

        $originalBookingNo = $firstResponse->json('data.results.0.booking_no');

        // Retry with same op_id -> duplicate returned
        $retryResponse = $this->withHeader('Authorization', 'Bearer ' . $token)
            ->postJson('/api/v1/sync/push', ['ops' => [$op]]);
        $retryResponse->assertStatus(200)
            ->assertJsonPath('data.results.0.status', 'duplicate')
            ->assertJsonPath('data.results.0.original.booking_no', $originalBookingNo);
    }

    public function test_push_booking_edit_and_optimistic_concurrency_conflict(): void
    {
        $token = $this->getExecutiveToken();
        $tenantId = $this->getTenantId();
        $party = Party::withoutTenantScope()->where('tenant_id', $tenantId)->first();
        $product = Product::withoutTenantScope()->where('tenant_id', $tenantId)->first();

        $createOpId = (string) Str::uuid();
        $bookingId = (string) Str::uuid();

        // 1. Create booking (version 1)
        $this->withHeader('Authorization', 'Bearer ' . $token)
            ->postJson('/api/v1/sync/push', [
                'ops' => [
                    [
                        'op_id' => $createOpId,
                        'type' => 'booking.create',
                        'booking_id' => $bookingId,
                        'device_created_at' => '2026-06-15T10:00:00.000000Z',
                        'payload' => [
                            'party_id' => $party->id,
                            'items' => [['product_id' => $product->id, 'quantity' => 5]],
                        ],
                    ],
                ],
            ]);

        // 2. Edit booking with matching base_version = 1 -> succeeds to version 2
        $editOpId1 = (string) Str::uuid();
        $editResponse1 = $this->withHeader('Authorization', 'Bearer ' . $token)
            ->postJson('/api/v1/sync/push', [
                'ops' => [
                    [
                        'op_id' => $editOpId1,
                        'type' => 'booking.edit',
                        'booking_id' => $bookingId,
                        'booking_date' => '2026-06-15',
                        'base_version' => 1,
                        'payload' => [
                            'remarks' => 'Changed quantity',
                            'items' => [['product_id' => $product->id, 'quantity' => 15]],
                        ],
                    ],
                ],
            ]);

        $editResponse1->assertStatus(200)
            ->assertJsonPath('data.results.0.status', 'applied')
            ->assertJsonPath('data.results.0.version', 2);

        // 3. Edit booking with stale base_version = 1 -> conflict!
        $editOpId2 = (string) Str::uuid();
        $editResponse2 = $this->withHeader('Authorization', 'Bearer ' . $token)
            ->postJson('/api/v1/sync/push', [
                'ops' => [
                    [
                        'op_id' => $editOpId2,
                        'type' => 'booking.edit',
                        'booking_id' => $bookingId,
                        'booking_date' => '2026-06-15',
                        'base_version' => 1,
                        'payload' => [
                            'remarks' => 'Another edit',
                            'items' => [['product_id' => $product->id, 'quantity' => 20]],
                        ],
                    ],
                ],
            ]);

        $editResponse2->assertStatus(200)
            ->assertJsonPath('data.results.0.status', 'conflict')
            ->assertJsonPath('data.results.0.error_code', 'VERSION_CONFLICT')
            ->assertJsonPath('data.results.0.server_booking.version', 2);
    }

    public function test_push_booking_cancel_and_edit_lock(): void
    {
        $token = $this->getExecutiveToken();
        $tenantId = $this->getTenantId();
        $party = Party::withoutTenantScope()->where('tenant_id', $tenantId)->first();
        $product = Product::withoutTenantScope()->where('tenant_id', $tenantId)->first();

        $createOpId = (string) Str::uuid();
        $bookingId = (string) Str::uuid();

        // 1. Create booking
        $this->withHeader('Authorization', 'Bearer ' . $token)
            ->postJson('/api/v1/sync/push', [
                'ops' => [
                    [
                        'op_id' => $createOpId,
                        'type' => 'booking.create',
                        'booking_id' => $bookingId,
                        'device_created_at' => '2026-06-15T10:00:00.000000Z',
                        'payload' => [
                            'party_id' => $party->id,
                            'items' => [['product_id' => $product->id, 'quantity' => 5]],
                        ],
                    ],
                ],
            ]);

        // 2. Cancel booking
        $cancelOpId = (string) Str::uuid();
        $cancelResponse = $this->withHeader('Authorization', 'Bearer ' . $token)
            ->postJson('/api/v1/sync/push', [
                'ops' => [
                    [
                        'op_id' => $cancelOpId,
                        'type' => 'booking.cancel',
                        'booking_id' => $bookingId,
                        'booking_date' => '2026-06-15',
                        'payload' => [
                            'reason' => 'Customer store was closed today',
                        ],
                    ],
                ],
            ]);

        $cancelResponse->assertStatus(200)
            ->assertJsonPath('data.results.0.status', 'applied');

        // 3. Attempt to edit cancelled booking -> rejected
        $editOpId = (string) Str::uuid();
        $editResponse = $this->withHeader('Authorization', 'Bearer ' . $token)
            ->postJson('/api/v1/sync/push', [
                'ops' => [
                    [
                        'op_id' => $editOpId,
                        'type' => 'booking.edit',
                        'booking_id' => $bookingId,
                        'booking_date' => '2026-06-15',
                        'base_version' => 2,
                        'payload' => [
                            'items' => [['product_id' => $product->id, 'quantity' => 10]],
                        ],
                    ],
                ],
            ]);

        $editResponse->assertStatus(200)
            ->assertJsonPath('data.results.0.status', 'rejected')
            ->assertJsonPath('data.results.0.error_code', 'BOOKING_CANCELLED');
    }

    public function test_manager_process_and_reopen_workflow(): void
    {
        $execToken = $this->getExecutiveToken();
        $mgrToken = $this->getManagerToken();
        $tenantId = $this->getTenantId();
        $party = Party::withoutTenantScope()->where('tenant_id', $tenantId)->first();
        $product = Product::withoutTenantScope()->where('tenant_id', $tenantId)->first();

        $bookingId = (string) Str::uuid();

        // 1. Executive creates booking
        $this->withHeader('Authorization', 'Bearer ' . $execToken)
            ->postJson('/api/v1/sync/push', [
                'ops' => [
                    [
                        'op_id' => (string) Str::uuid(),
                        'type' => 'booking.create',
                        'booking_id' => $bookingId,
                        'device_created_at' => '2026-06-15T10:00:00.000000Z',
                        'payload' => [
                            'party_id' => $party->id,
                            'items' => [['product_id' => $product->id, 'quantity' => 4]],
                        ],
                    ],
                ],
            ]);

        // 2. Executive cannot mark processed
        $execProcResponse = $this->withHeader('Authorization', 'Bearer ' . $execToken)
            ->postJson("/api/v1/bookings/{$bookingId}/process?booking_date=2026-06-15");
        $execProcResponse->assertStatus(403);

        auth()->forgetGuards();

        // 3. Manager marks processed
        $mgrProcResponse = $this->withHeader('Authorization', 'Bearer ' . $mgrToken)
            ->postJson("/api/v1/bookings/{$bookingId}/process?booking_date=2026-06-15");
        $mgrProcResponse->assertStatus(200)
            ->assertJsonPath('data.message', 'Booking marked as processed.');

        auth()->forgetGuards();

        // 4. Executive cannot edit processed booking
        $editResponse = $this->withHeader('Authorization', 'Bearer ' . $execToken)
            ->postJson('/api/v1/sync/push', [
                'ops' => [
                    [
                        'op_id' => (string) Str::uuid(),
                        'type' => 'booking.edit',
                        'booking_id' => $bookingId,
                        'booking_date' => '2026-06-15',
                        'base_version' => 2,
                        'payload' => [
                            'items' => [['product_id' => $product->id, 'quantity' => 10]],
                        ],
                    ],
                ],
            ]);
        $editResponse->assertStatus(200)
            ->assertJsonPath('data.results.0.status', 'rejected')
            ->assertJsonPath('data.results.0.error_code', 'BOOKING_LOCKED');

        auth()->forgetGuards();

        // 5. Manager reopens booking
        $reopenResponse = $this->withHeader('Authorization', 'Bearer ' . $mgrToken)
            ->postJson("/api/v1/bookings/{$bookingId}/reopen?booking_date=2026-06-15");
        $reopenResponse->assertStatus(200)
            ->assertJsonPath('data.message', 'Booking reopened.');
    }

    public function test_booking_queries_and_sync_pull_for_executive(): void
    {
        $execToken = $this->getExecutiveToken();
        $tenantId = $this->getTenantId();
        $party = Party::withoutTenantScope()->where('tenant_id', $tenantId)->first();
        $product = Product::withoutTenantScope()->where('tenant_id', $tenantId)->first();
        $bookingId = (string) Str::uuid();

        // Create booking
        $this->withHeader('Authorization', 'Bearer ' . $execToken)
            ->postJson('/api/v1/sync/push', [
                'ops' => [
                    [
                        'op_id' => (string) Str::uuid(),
                        'type' => 'booking.create',
                        'booking_id' => $bookingId,
                        'device_created_at' => '2026-06-15T10:00:00.000000Z',
                        'payload' => [
                            'party_id' => $party->id,
                            'remarks' => 'Test notes',
                            'items' => [['product_id' => $product->id, 'quantity' => 7]],
                        ],
                    ],
                ],
            ]);

        // GET /api/v1/bookings
        $listResponse = $this->withHeader('Authorization', 'Bearer ' . $execToken)
            ->getJson('/api/v1/bookings?booking_date=2026-06-15');

        $listResponse->assertStatus(200)
            ->assertJsonStructure(['data' => ['items', 'pagination']]);
        $this->assertNotEmpty($listResponse->json('data.items'));

        // GET /api/v1/bookings/{id}
        $detailResponse = $this->withHeader('Authorization', 'Bearer ' . $execToken)
            ->getJson("/api/v1/bookings/{$bookingId}?booking_date=2026-06-15");

        $detailResponse->assertStatus(200)
            ->assertJsonPath('data.booking.id', $bookingId)
            ->assertJsonPath('data.booking.party_name', $party->name)
            ->assertJsonCount(1, 'data.booking.items')
            ->assertJsonCount(1, 'data.booking.events');

        // GET /api/v1/sync/bookings
        $pullResponse = $this->withHeader('Authorization', 'Bearer ' . $execToken)
            ->getJson('/api/v1/sync/bookings?fy=2026-27');

        $pullResponse->assertStatus(200)
            ->assertJsonStructure(['data' => ['items', 'has_more']]);
        $this->assertNotEmpty($pullResponse->json('data.items'));
    }
}
