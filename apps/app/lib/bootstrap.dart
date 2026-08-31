import 'package:ai_embeddings/ai_embeddings.dart';
import 'package:ai_llm/ai_llm.dart';
import 'package:ai_orchestration/ai_orchestration.dart';
import 'package:core_contracts/core_contracts.dart';
import 'package:core_events/core_events.dart';
import 'package:core_kernel/core_kernel.dart';
import 'package:data_sqlcipher/data_sqlcipher.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:get_it/get_it.dart';
import 'package:platform_android/platform_android.dart';

import 'di/service_locator.dart';
import 'di/tools_registration.dart';

class BootstrappedServices {
  BootstrappedServices({required this.riverpodOverrides});
  final List<Override> riverpodOverrides;
}

/// Wires every service. Order matters — see the DI section of the spec.
Future<BootstrappedServices> bootstrap() async {
  final gi = GetIt.instance;

  const clock = SystemClock();
  gi.registerSingleton<Clock>(clock);

  // Platform bridges.
  final keystore = AndroidKeystoreService();
  await keystore.ensureMasterKey();
  gi.registerSingleton<KeystoreService>(keystore);
  gi.registerSingleton<BiometricService>(AndroidBiometricService());
  gi.registerSingleton<NotificationListenerBridge>(AndroidNotificationListenerBridge());

  // Storage.
  final db = await Db.open(keystore: keystore);
  gi.registerSingleton<Db>(db);

  final bus = EventBus();
  gi.registerSingleton<EventBus>(bus);

  // Audit — registered first because domain DAOs use it as an interceptor.
  final auditDao = AuditDao(db);
  gi.registerSingleton<AuditService>(auditDao);
  bus.addInterceptor((e) {
    if (!e.consequential) return;
    auditDao.write(AuditEntry(
      id: Ulid.now(),
      at: e.at,
      actor: 'assistant',
      kind: AuditKind.decision,
      subject: e.runtimeType.toString(),
      detail: {'event': e.runtimeType.toString(), 'consequential': true},
    ));
  });

  // Consent.
  final consentDao = ConsentsDao(db, clock: clock);
  gi.registerSingleton<ConsentService>(consentDao);

  // Domain DAOs.
  final embedder = FakeEmbeddingProvider();
  gi.registerSingleton<EmbeddingProvider>(embedder);
  gi.registerSingleton<MemoryService>(MemoryDao(db, embedder, bus, clock: clock));
  gi.registerSingleton<TasksService>(TasksDao(db, bus, clock: clock));
  gi.registerSingleton<EventsService>(EventsDao(db, clock: clock));
  gi.registerSingleton<ContactsService>(ContactsDao(db, clock: clock));

  final outbound = IntentMessageOutbound();
  gi.registerSingleton<MessagesService>(MessagesDao(db, outbound, bus, clock: clock));
  gi.registerSingleton<ExpensesService>(ExpensesDao(db, bus, clock: clock));
  gi.registerSingleton<GoalsService>(GoalsDao(db, clock: clock));
  gi.registerSingleton<LearningService>(LearningDao(db, clock: clock));
  gi.registerSingleton<TravelService>(TravelDao(db, clock: clock));
  gi.registerSingleton<NotificationsService>(NotificationsDao(db, clock: clock));
  gi.registerSingleton<GraphService>(GraphDao(db));

  final documentsDao = DocumentsDao(db, AndroidVaultCipher(), consentDao, bus, clock: clock);
  gi.registerSingleton<DocumentsService>(documentsDao);

  // AI runtime.
  final fakeLlm = FakeLlmProvider(tier: LlmTier.small);
  gi.registerSingleton<LlmRouter>(SimpleLlmRouter({LlmTier.small: fakeLlm}));
  final registry = ToolRegistry(consentDao);
  registerCoreTools(registry, gi);
  gi.registerSingleton<ToolRegistry>(registry);

  final orchestrator = Orchestrator(
    router: gi<LlmRouter>(),
    memory: gi<MemoryService>(),
    tools: registry,
    clock: clock,
  );
  gi.registerSingleton<Orchestrator>(orchestrator);

  return BootstrappedServices(
    riverpodOverrides: locatorOverrides(gi),
  );
}
