import 'motion_sensor.dart';

/// Off the web, no browser sensor: Android has its own.
MotionSensor? motionSensor() => null;
