String shuttleDirection(String origin, String destination) =>
    destination.isEmpty ? '$origin 发车' : '$origin → $destination';
