import 'package:ai_orchestration/ai_orchestration.dart';
import 'package:core_contracts/core_contracts.dart';
import 'package:core_kernel/core_kernel.dart';
import 'package:test/test.dart';

void main() {
  group('Orchestrator with FakeLlm and empty memory', () {
    late Orchestrator orch;
    late _RecordingMemory memory;
    late ToolRegistry tools;
    late bool taskHandlerCalled;

    setUp(() {
      taskHandlerCalled = false;
      final llm = _FakeSmallLlm();
      final router = _SingleTierRouter(llm);
      memory = _RecordingMemory();
      final consent = _AlwaysConsent();
      tools = ToolRegistry(consent);
      tools.register(Tool(
        id: 'tasks.create',
        description: 'Create a task.',
        inputKeys: const ['title'],
        sideEffects: SideEffects.execute,
        handler: (input) async {
          taskHandlerCalled = true;
          return Success<Map<String, Object?>>({
            'task_id': 'x',
            'title': input['title'] as String? ?? '',
          });
        },
      ));
      orch = Orchestrator(router: router, memory: memory, tools: tools);
    });

    test('execute tools are blocked when no confirmation callback is supplied', () async {
      final turn = await orch.run('remind me to renew my Aadhaar');
      expect(turn.outcome, isA<PendingUser<Object?>>());
      expect(taskHandlerCalled, isFalse);
    });

    test('approved execute tool runs', () async {
      final turn = await orch.run(
        'remind me to renew my Aadhaar',
        onNeedsConfirmation: (_) async => true,
      );
      expect(turn.envelope?.intent, KnownIntents.createTask);
      expect(turn.outcome, isA<Success<Object?>>());
      expect(taskHandlerCalled, isTrue);
    });

    test('declined execute tool does not run', () async {
      final turn = await orch.run(
        'remind me to renew my Aadhaar',
        onNeedsConfirmation: (_) async => false,
      );
      expect(turn.outcome, isA<PendingUser<Object?>>());
      expect(taskHandlerCalled, isFalse);
    });

    test('unknown low-confidence goes to PendingUser', () async {
      final turn = await orch.run('foo bar');
      expect(turn.outcome, isA<PendingUser<Object?>>());
    });
  });
}

class _FakeSmallLlm implements LlmProvider {
  @override
  final LlmTier tier = LlmTier.small;
  @override
  final bool isAvailable = true;

  @override
  Future<ActionResult<LlmResponse>> complete(LlmRequest req) async {
    final u = req.userPrompt.toLowerCase();
    final env = u.contains('remind')
        ? '{"intent":"create_task","confidence":0.9,"slots":{"title":"${req.userPrompt}"},"needs_confirmation":true,"grounding":{"used_memory":[],"assumptions":[]}}'
        : '{"intent":"search_memory","confidence":0.5,"slots":{"query":"${req.userPrompt}"},"needs_confirmation":false,"grounding":{"used_memory":[],"assumptions":[]}}';
    return Success(LlmResponse(text: env, tier: LlmTier.small, latencyMs: 1));
  }
}

class _SingleTierRouter implements LlmRouter {
  _SingleTierRouter(this._llm);
  final LlmProvider _llm;
  @override
  LlmProvider providerFor(LlmTier tier) => _llm;
  @override
  LlmTier classify(String userPrompt) => LlmTier.small;
}

class _RecordingMemory implements MemoryService {
  @override
  Future<List<MemoryHit>> retrieve(MemoryQuery q) async => const [];
  @override
  Future<ActionResult<MemoryEntry>> record(MemoryEntry entry) async => Success(entry);
  @override
  Future<ActionResult<void>> forget(String id) async => const Success(null);
  @override
  Future<MemoryEntry?> get(String id) async => null;
  @override
  Stream<MemoryEntry> watchByTag(String tag) => const Stream.empty();
}

class _AlwaysConsent implements ConsentService {
  @override
  Future<ConsentRecord?> currentGrant(String purpose, {String? scope}) async => null;
  @override
  Future<bool> isGranted(String purpose, {String? scope}) async => true;
  @override
  Future<ActionResult<ConsentRecord>> grant({
    required String purpose,
    String? scope,
    Duration? ttl,
    String? detail,
  }) async => Success(ConsentRecord(
        id: 'x',
        purpose: purpose,
        granted: true,
        grantedAt: DateTime.now(),
      ));
  @override
  Future<ActionResult<void>> revoke(String purpose, {String? scope}) async => const Success(null);
  @override
  Stream<List<ConsentRecord>> watchAll() => const Stream.empty();
}
