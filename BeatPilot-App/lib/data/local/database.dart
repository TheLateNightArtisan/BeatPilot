import 'package:drift/drift.dart';

// Tables for local master data cache
class LocalBeats extends Table {
  TextColumn get id => text()();
  TextColumn get tenantId => text()();
  TextColumn get name => text()();
  TextColumn get code => text().nullable()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class LocalAreas extends Table {
  TextColumn get id => text()();
  TextColumn get tenantId => text()();
  TextColumn get beatId => text()();
  TextColumn get name => text()();
  TextColumn get code => text().nullable()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class LocalParties extends Table {
  TextColumn get id => text()();
  TextColumn get tenantId => text()();
  TextColumn get beatId => text()();
  TextColumn get areaId => text()();
  TextColumn get name => text()();
  TextColumn get phone => text().nullable()();
  TextColumn get address => text().nullable()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class LocalProducts extends Table {
  TextColumn get id => text()();
  TextColumn get tenantId => text()();
  TextColumn get name => text()();
  TextColumn get unit => text().nullable()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  BoolColumn get hasBookings => boolean().withDefault(const Constant(false))();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

// Tables for offline bookings and items
class LocalBookings extends Table {
  TextColumn get id => text()(); // UUID generated on device
  TextColumn get bookingNo => text().nullable()(); // Assigned by server (e.g. BB-2627-000001)
  TextColumn get bookingDate => text()(); // YYYY-MM-DD
  TextColumn get tenantId => text()();
  TextColumn get beatId => text()();
  TextColumn get areaId => text()();
  TextColumn get partyId => text()();
  TextColumn get beatName => text()();
  TextColumn get areaName => text()();
  TextColumn get partyName => text()();
  TextColumn get remarks => text().nullable()();
  IntColumn get itemCount => integer()();
  IntColumn get totalQty => integer()();
  TextColumn get status => text()(); // pending, sending, synced, conflict, failed, cancelled
  IntColumn get version => integer().withDefault(const Constant(1))();
  DateTimeColumn get processedAt => dateTime().nullable()();
  DateTimeColumn get deviceCreatedAt => dateTime()();
  DateTimeColumn get syncedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

class LocalBookingItems extends Table {
  TextColumn get id => text()();
  TextColumn get bookingId => text()();
  TextColumn get productId => text()();
  TextColumn get productName => text()();
  TextColumn get unit => text().nullable()();
  IntColumn get quantity => integer()();
  IntColumn get lineNo => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

// Sync Outbox queue for offline-first synchronization
class SyncOutbox extends Table {
  TextColumn get opId => text()();
  TextColumn get type => text()(); // booking.create, booking.edit, booking.cancel
  TextColumn get bookingId => text()();
  TextColumn get payloadJson => text()();
  TextColumn get status => text()(); // pending, sending, synced, conflict, failed
  IntColumn get retryCount => integer().withDefault(const Constant(0))();
  TextColumn get errorMessage => text().nullable()();
  DateTimeColumn get deviceCreatedAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {opId};
}
