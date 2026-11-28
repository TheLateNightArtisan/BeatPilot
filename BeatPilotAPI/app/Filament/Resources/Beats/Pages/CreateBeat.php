<?php

namespace App\Filament\Resources\Beats\Pages;

use App\Filament\Resources\Beats\BeatResource;
use Filament\Resources\Pages\CreateRecord;

class CreateBeat extends CreateRecord
{
    protected static string $resource = BeatResource::class;

    protected function getRedirectUrl(): string
    {
        return $this->getResource()::getUrl('index');
    }
}
