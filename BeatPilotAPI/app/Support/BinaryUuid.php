<?php

namespace App\Support;

class BinaryUuid
{
    /**
     * Convert 36-char string UUID to 16-byte binary.
     */
    public static function toBinary(?string $uuid): ?string
    {
        if (empty($uuid)) {
            return null;
        }

        $clean = str_replace('-', '', $uuid);
        if (strlen($clean) !== 32) {
            return null;
        }

        return hex2bin($clean) ?: null;
    }

    /**
     * Convert 16-byte binary to 36-char string UUID.
     */
    public static function toUuid(?string $binary): ?string
    {
        if (empty($binary) || strlen($binary) !== 16) {
            return null;
        }

        $hex = bin2hex($binary);
        return vsprintf('%s%s-%s-%s-%s-%s%s%s', str_split($hex, 4));
    }

    /**
     * Alias for toBinary
     */
    public static function uuidToBinary(?string $uuid): ?string
    {
        return self::toBinary($uuid);
    }

    /**
     * Alias for toUuid
     */
    public static function binaryToUuid(?string $binary): ?string
    {
        return self::toUuid($binary);
    }
}
