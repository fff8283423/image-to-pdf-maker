import 'package:dartz/dartz.dart';
import 'package:paperwise_pdf_maker/core/models/failure.dart';
import '../../domain/entities/settings_entity.dart';
import '../../domain/repositories/settings_repository.dart';
import '../datasources/shared_prefs_datasource.dart';
import '../models/settings_model.dart';

class SettingsRepositoryImpl implements SettingsRepository {
  final SettingsDataSource dataSource;

  SettingsRepositoryImpl(this.dataSource);

  @override
  Future<Either<Failure, SettingsEntity>> getSettings() async {
    try {
      final model = await dataSource.loadSettings();
      return Right(model.toEntity());
    } catch (e) {
      return Left(SettingsFailure('读取设置失败：$e'));
    }
  }

  @override
  Future<Either<Failure, void>> saveSettings(SettingsEntity settings) async {
    try {
      final model = SettingsModel.fromEntity(settings);
      await dataSource.saveSettings(model);
      return const Right(null);
    } catch (e) {
      return Left(SettingsFailure('保存设置失败：$e'));
    }
  }

  /// 本应用完全离线，不检查更新。
  @override
  Future<Either<Failure, String?>> checkForUpdates() async {
    return const Right(null);
  }
}
