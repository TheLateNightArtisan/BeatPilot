<?php

namespace App\Filament\Resources\FyDatabases\Pages;

use App\Filament\Resources\FyDatabases\FyDatabaseResource;
use Filament\Actions\DeleteAction;
use Filament\Resources\Pages\EditRecord;

class EditFyDatabase extends EditRecord
{
    protected static string $resource = FyDatabaseResource::class;

    protected function getHeaderActions(): array
    {
        return [
            DeleteAction::make(),
        ];
    }

    protected function getRedirectUrl(): string
    {
        return $this->getResource()::getUrl('index');
    }
}
