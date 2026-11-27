<?php

namespace App\Models\Traits;

use App\Support\BinaryUuid;
use Illuminate\Support\Str;

trait HasBinaryUuid
{
    public static function uuidToBinary(?string $uuid): ?string
    {
        return BinaryUuid::toBinary($uuid);
    }

    public static function binaryToUuid(?string $binary): ?string
    {
        return BinaryUuid::toUuid($binary);
    }

    protected static function bootHasBinaryUuid(): void
    {
        static::creating(function ($model) {
            $keyName = $model->getKeyName();
            if (empty($model->{$keyName})) {
                $uuid = (string) Str::uuid();
                $model->{$keyName} = BinaryUuid::toBinary($uuid);
            } elseif (is_string($model->{$keyName}) && strlen($model->{$keyName}) === 36) {
                $model->{$keyName} = BinaryUuid::toBinary($model->{$keyName});
            }
        });
    }

    public function getIncrementing(): bool
    {
        return false;
    }

    public function getKeyType(): string
    {
        return 'string';
    }

    public function getUuidAttribute(string $key): ?string
    {
        $value = $this->attributes[$key] ?? null;
        return is_string($value) && strlen($value) === 16 ? BinaryUuid::toUuid($value) : $value;
    }

    public function setUuidAttribute(string $key, ?string $value): void
    {
        if (is_string($value) && strlen($value) === 36) {
            $this->attributes[$key] = BinaryUuid::toBinary($value);
        } else {
            $this->attributes[$key] = $value;
        }
    }
}
