/// Kernel primitives shared by every package in Personal Life OS.
///
/// Contains the three-outcome [ActionResult], the [ActionEnvelope], the
/// [Ids] generator, the [Clock] abstraction, and structured [Failure] types.
library core_kernel;

export 'src/action_envelope.dart';
export 'src/clock.dart';
export 'src/evidence.dart';
export 'src/failure.dart';
export 'src/ids.dart';
export 'src/result.dart';
export 'src/user_ask.dart';
