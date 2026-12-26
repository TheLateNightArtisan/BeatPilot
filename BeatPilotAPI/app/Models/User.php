<?php

namespace App\Models;

use App\Models\Traits\BelongsToTenant;
use Filament\Models\Contracts\FilamentUser;
use Filament\Panel;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\SoftDeletes;
use Illuminate\Foundation\Auth\User as Authenticatable;
use Illuminate\Notifications\Notifiable;
use Illuminate\Support\Str;
use Laravel\Sanctum\HasApiTokens;

class User extends Authenticatable implements FilamentUser
{
    use HasApiTokens, HasFactory, Notifiable, SoftDeletes, BelongsToTenant;

    protected $connection = 'master';
    public $incrementing = false;
    protected $keyType = 'string';

    protected $fillable = [
        'id',
        'tenant_id',
        'role',
        'name',
        'username',
        'phone',
        'password',
        'mpin',
        'must_change_password',
        'is_active',
        'force_logout_at',
        'deactivated_at',
        'failed_login_attempts',
        'lockout_count',
        'locked_until',
        'last_failed_login_at',
        'last_login_at',
        'created_by',
    ];

    protected $hidden = [
        'password',
        'mpin',
        'remember_token',
    ];

    protected $appends = [
        'has_mpin',
    ];

    public function getHasMpinAttribute(): bool
    {
        return !empty($this->mpin);
    }

    protected $casts = [
        'must_change_password' => 'boolean',
        'is_active' => 'boolean',
        'force_logout_at' => 'datetime:Y-m-d H:i:s.u',
        'deactivated_at' => 'datetime:Y-m-d H:i:s.u',
        'failed_login_attempts' => 'integer',
        'lockout_count' => 'integer',
        'locked_until' => 'datetime:Y-m-d H:i:s.u',
        'last_failed_login_at' => 'datetime:Y-m-d H:i:s.u',
        'last_login_at' => 'datetime:Y-m-d H:i:s.u',
        'created_at' => 'datetime:Y-m-d H:i:s.u',
        'updated_at' => 'datetime:Y-m-d H:i:s.u',
        'deleted_at' => 'datetime:Y-m-d H:i:s.u',
    ];

    public function isLockedOut(): bool
    {
        if (!$this->locked_until) {
            return false;
        }
        return \Carbon\Carbon::now('UTC')->lt($this->locked_until);
    }

    public function lockoutRemainingSeconds(): int
    {
        if (!$this->locked_until) {
            return 0;
        }
        $now = \Carbon\Carbon::now('UTC');
        return $now->lt($this->locked_until) ? (int) $now->diffInSeconds($this->locked_until) : 0;
    }

    /**
     * Record a failed password or MPIN attempt.
     * Locks after 3 failed attempts for 15 minutes, escalating +5 minutes per additional wrong attempt.
     *
     * @return array{locked: bool, locked_until: ?string, retry_after_seconds: int, attempts_remaining: int, lock_minutes: int}
     */
    public function recordFailedAuthAttempt(): array
    {
        $now = \Carbon\Carbon::now('UTC');
        $attempts = ((int) ($this->failed_login_attempts ?? 0)) + 1;
        $this->failed_login_attempts = min($attempts, 250);
        $this->last_failed_login_at = $now;

        if ($attempts >= 3) {
            $this->lockout_count = min(((int) ($this->lockout_count ?? 0)) + 1, 250);
            $lockMinutes = min(15 + (($attempts - 3) * 5), 1440);
            $lockedUntil = $now->copy()->addMinutes($lockMinutes);
            $this->locked_until = $lockedUntil;
            $this->save();

            return [
                'locked' => true,
                'locked_until' => $lockedUntil->toISOString(),
                'retry_after_seconds' => $lockMinutes * 60,
                'attempts_remaining' => 0,
                'lock_minutes' => $lockMinutes,
            ];
        }

        $this->save();

        return [
            'locked' => false,
            'locked_until' => null,
            'retry_after_seconds' => 0,
            'attempts_remaining' => max(0, 3 - $attempts),
            'lock_minutes' => 0,
        ];
    }

    public function clearFailedAuthAttempts(): void
    {
        if (
            (int) ($this->failed_login_attempts ?? 0) > 0 ||
            (int) ($this->lockout_count ?? 0) > 0 ||
            $this->locked_until !== null
        ) {
            $this->failed_login_attempts = 0;
            $this->lockout_count = 0;
            $this->locked_until = null;
            $this->last_failed_login_at = null;
            $this->save();
        }
    }

    public function forceLogout(): void
    {
        $now = \Carbon\Carbon::now('UTC');
        $this->force_logout_at = $now;
        $this->saveQuietly();
        $this->tokens()->delete();
    }

    protected static function booted(): void
    {
        static::creating(function ($model) {
            if (empty($model->id)) {
                $model->id = (string) Str::uuid();
            }
        });

        static::saving(function (self $model) {
            if ($model->isDirty('is_active')) {
                $now = \Carbon\Carbon::now('UTC');
                if (!$model->is_active) {
                    $model->deactivated_at ??= $now;
                    $model->force_logout_at = $now;
                } else {
                    $model->deactivated_at = null;
                }
            }
        });

        static::saved(function (self $model) {
            if ($model->wasChanged('is_active') && !$model->is_active) {
                $model->tokens()->delete();
            }
        });

        static::deleting(function (self $model) {
            $now = \Carbon\Carbon::now('UTC');
            $model->deactivated_at ??= $now;
            $model->force_logout_at = $now;
            if (!$model->isForceDeleting()) {
                $model->saveQuietly();
            }
            $model->tokens()->delete();
        });
    }

    public function tenant()
    {
        return $this->belongsTo(Tenant::class);
    }

    public function devices()
    {
        return $this->hasMany(Device::class);
    }

    public function isSuperAdmin(): bool
    {
        return $this->role === 'super_admin';
    }

    public function isAdmin(): bool
    {
        return in_array($this->role, ['super_admin', 'admin'], true);
    }

    public function isManager(): bool
    {
        return $this->role === 'manager';
    }

    public function isExecutive(): bool
    {
        return $this->role === 'executive';
    }

    public function canAccessPanel(Panel $panel): bool
    {
        if (!in_array($this->role, ['super_admin', 'admin'], true) || !(bool) $this->is_active) {
            return false;
        }

        if (!$this->isSuperAdmin() && !empty($this->tenant_id)) {
            $tenant = $this->tenant()->first();
            return $tenant !== null && $tenant->status === 'active';
        }

        return true;
    }
}
