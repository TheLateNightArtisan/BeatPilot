<?php

namespace App\Filament\Pages\Auth;

use Filament\Auth\Pages\EditProfile as BaseEditProfile;
use Filament\Facades\Filament;
use Filament\Forms\Components\TextInput;
use Filament\Schemas\Components\Component;
use Filament\Schemas\Components\Utilities\Get;
use Illuminate\Contracts\Support\Htmlable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Support\Arr;
use Illuminate\Support\Facades\Hash;
use SensitiveParameter;

class EditProfile extends BaseEditProfile
{
    public function getHeading(): string | Htmlable
    {
        if ($this->getUser()->must_change_password) {
            return 'Password Change Required';
        }

        return parent::getHeading();
    }

    public function getSubheading(): string | Htmlable | null
    {
        if ($this->getUser()->must_change_password) {
            return 'Your administrator requires you to update your password before proceeding.';
        }

        return parent::getSubheading();
    }

    protected function getPasswordFormComponent(): Component
    {
        $comp = parent::getPasswordFormComponent();

        if ($this->getUser()->must_change_password) {
            $comp->required()
                ->helperText('Please set a new secure password of at least 8 characters.');
        }

        return $comp;
    }

    protected function getCurrentPasswordFormComponent(): Component
    {
        $comp = parent::getCurrentPasswordFormComponent();

        // If forced password change is active, do not require the old/initial password
        if ($this->getUser()->must_change_password) {
            $comp->visible(false)->required(false);
        }

        return $comp;
    }

    protected function handleRecordUpdate(Model $record, #[SensitiveParameter] array $data): Model
    {
        if (!empty($data['password'])) {
            $record->password = Hash::make($data['password']);
            $record->must_change_password = false;
        }

        $record->fill(Arr::except($data, ['password', 'passwordConfirmation', 'currentPassword']));
        $record->save();

        return $record;
    }

    protected function getRedirectUrl(): ?string
    {
        return Filament::getUrl();
    }
}
