String fieldLabel(Object? value) =>
    value is String || value is num ? '$value'.trim() : '';
