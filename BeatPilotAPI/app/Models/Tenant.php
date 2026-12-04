<?php

namespace App\Models;

use Carbon\Carbon;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\SoftDeletes;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

class Tenant extends Model
{
    use HasFactory, SoftDeletes;

    protected $connection = 'master';
    public $incrementing = false;
    protected $keyType = 'string';

    protected $fillable = [
        'id',
        'code',
        'name',
        'contact_name',
        'phone',
        'email',
        'address',
        'status',
        'force_logout_at',
        'data_epoch',
        'settings',
    ];

    protected $casts = [
        'settings' => 'array',
        'data_epoch' => 'integer',
        'force_logout_at' => 'datetime:Y-m-d H:i:s.u',
        'created_at' => 'datetime:Y-m-d H:i:s.u',
        'updated_at' => 'datetime:Y-m-d H:i:s.u',
        'deleted_at' => 'datetime:Y-m-d H:i:s.u',
    ];

    public function forceLogoutAllUsers(?string $excludeUserId = null): int
    {
        $now = Carbon::now('UTC');
        $userIds = User::withoutTenantScope()
            ->withTrashed()
            ->where('tenant_id', $this->id)
            ->when($excludeUserId, fn ($q) => $q->where('id', '!=', $excludeUserId))
            ->pluck('id');

        if ($userIds->isEmpty()) {
            return 0;
        }

        User::withoutTenantScope()
            ->whereIn('id', $userIds)
            ->update(['force_logout_at' => $now->format('Y-m-d H:i:s.u')]);

        $deleted = DB::connection('master')
            ->table('personal_access_tokens')
            ->where('tokenable_type', User::class)
            ->whereIn('tokenable_id', $userIds->all())
            ->delete();

        if ($excludeUserId === null) {
            $this->force_logout_at = $now;
            $this->saveQuietly();
        }

        return (int) $deleted;
    }

    public static function bumpAllEpochs(): void
    {
        DB::connection('master')->table('tenants')->increment('data_epoch');
    }

    protected static function booted(): void
    {
        static::creating(function ($model) {
            if (empty($model->id)) {
                $model->id = (string) Str::uuid();
            }
            $model->data_epoch ??= 1;
        });

        static::saved(function (self $model) {
            if ($model->wasChanged('status') && $model->status !== 'active') {
                $model->forceLogoutAllUsers();
            }
        });

        static::deleting(function (self $model) {
            $model->forceLogoutAllUsers();
        });
    }

    public function users()
    {
        return $this->hasMany(User::class);
    }

    public function beats()
    {
        return $this->hasMany(Beat::class);
    }

    public function products()
    {
        return $this->hasMany(Product::class);
    }
}
