import 'package:camera/camera.dart';
// Inference adapters must return observed events only, never fabricated measurements.
class VisionEvent {final String id,kind;final DateTime time;final double confidence;final Map<String,double> measurements;const VisionEvent(this.id,this.kind,this.time,this.confidence,this.measurements);}
abstract class VisionEngine {bool get available;String get status;Future<List<VisionEvent>> process(CameraImage frame);Future<void> dispose();}
class ManualVisionEngine implements VisionEngine { @override bool get available=>false;@override String get status=>'No validated model installed. Manual logging only.';@override Future<List<VisionEvent>> process(CameraImage frame)async=>const [];@override Future<void> dispose()async{} }
