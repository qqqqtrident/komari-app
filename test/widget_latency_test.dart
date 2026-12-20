import 'package:flutter_test/flutter_test.dart';
import 'package:komari_app/core/utils/widget_latency.dart';
import 'package:komari_app/data/models/app_settings.dart';
import 'package:komari_app/data/models/komari_models.dart';

PingStat _stat(
  String name, {
  int latest = 120,
  int avg = 130,
  double tail = 260,
  double loss = 0,
  int max = 900,
}) => PingStat(
  taskId: name,
  name: name,
  latest: latest,
  avg: avg,
  tail: tail,
  loss: loss,
  min: 100,
  max: max,
);

void main() {
  group('classifyCarrier', () {
    test('matches Chinese carrier task names', () {
      expect(classifyCarrier('福建电信'), WidgetCarrier.telecom);
      expect(classifyCarrier('北京联通'), WidgetCarrier.unicom);
      expect(classifyCarrier('杭州移动'), WidgetCarrier.mobile);
    });

    test('matches abbreviation task names', () {
      expect(classifyCarrier('CT-GZ'), WidgetCarrier.telecom);
      expect(classifyCarrier('CUCC v4'), WidgetCarrier.unicom);
      expect(classifyCarrier('CMCC v6'), WidgetCarrier.mobile);
      expect(classifyCarrier('China Mobile'), WidgetCarrier.mobile);
      expect(classifyCarrier('cm'), WidgetCarrier.mobile);
    });

    test('does not false-positive on unrelated names', () {
      expect(classifyCarrier('direct'), isNull);
      expect(classifyCarrier('custom target'), isNull);
      expect(classifyCarrier('Google DNS'), isNull);
    });
  });

  group('carrierPingStat', () {
    test('picks the lowest-loss task per carrier', () {
      final status = NodeStatus(
        uuid: 'n1',
        online: true,
        ping: {
          '1': _stat('福建电信', avg: 110, loss: 5),
          '2': _stat('上海电信', avg: 140, loss: 0),
          '3': _stat('杭州移动', avg: 90),
        },
      );
      expect(carrierPingStat(status, WidgetCarrier.telecom)?.name, '上海电信');
      expect(carrierPingStat(status, WidgetCarrier.mobile)?.name, '杭州移动');
      expect(carrierPingStat(status, WidgetCarrier.unicom), isNull);
      expect(carrierPingStat(null, WidgetCarrier.telecom), isNull);
    });
  });

  group('formatCarrierLatency', () {
    test('formats each metric', () {
      final stat = _stat('福建电信');
      expect(
        formatCarrierLatency(
          stat,
          LatencyWidgetMetric.latest,
          showLoss: false,
          online: true,
        ),
        '120ms',
      );
      expect(
        formatCarrierLatency(
          stat,
          LatencyWidgetMetric.avg,
          showLoss: false,
          online: true,
        ),
        '130ms',
      );
      expect(
        formatCarrierLatency(
          stat,
          LatencyWidgetMetric.tail,
          showLoss: false,
          online: true,
        ),
        '260ms',
      );
      expect(
        formatCarrierLatency(
          stat,
          LatencyWidgetMetric.max,
          showLoss: false,
          online: true,
        ),
        '900ms',
      );
    });

    test('appends loss when enabled and present', () {
      final stat = _stat('福建电信', loss: 2.04);
      expect(
        formatCarrierLatency(
          stat,
          LatencyWidgetMetric.latest,
          showLoss: true,
          online: true,
        ),
        '120ms·2.0%',
      );
    });

    test('lost latest sample falls back to avg; offline/missing is --', () {
      expect(
        formatCarrierLatency(
          _stat('福建电信', latest: -1),
          LatencyWidgetMetric.latest,
          showLoss: false,
          online: true,
        ),
        '130ms',
      );
      expect(
        formatCarrierLatency(
          _stat('福建电信'),
          LatencyWidgetMetric.latest,
          showLoss: false,
          online: false,
        ),
        '--',
      );
      expect(
        formatCarrierLatency(
          null,
          LatencyWidgetMetric.latest,
          showLoss: false,
          online: true,
        ),
        '--',
      );
    });
  });

  group('resolveLatencyWidgetNodes', () {
    test('auto fills with the first two nodes', () {
      expect(resolveLatencyWidgetNodes(allUuids: ['a', 'b', 'c']), ['a', 'b']);
    });

    test('explicit picks win and missing slots auto-fill', () {
      expect(
        resolveLatencyWidgetNodes(allUuids: ['a', 'b', 'c'], secondPick: 'c'),
        ['c', 'a'],
      );
      expect(
        resolveLatencyWidgetNodes(
          allUuids: ['a', 'b', 'c'],
          firstPick: 'c',
          secondPick: 'a',
        ),
        ['c', 'a'],
      );
    });

    test('stale or duplicate picks are ignored', () {
      expect(
        resolveLatencyWidgetNodes(
          allUuids: ['a', 'b'],
          firstPick: 'gone',
          secondPick: 'gone',
        ),
        ['a', 'b'],
      );
      expect(resolveLatencyWidgetNodes(allUuids: ['a']), ['a']);
      expect(resolveLatencyWidgetNodes(allUuids: []), isEmpty);
    });
  });

  group('AppSettings latency widget fields', () {
    test('defaults to dual-node latest latency', () {
      const settings = AppSettings();
      expect(settings.latencyWidgetMode, LatencyWidgetMode.dualLatency);
      expect(settings.latencyWidgetMetric, LatencyWidgetMetric.latest);
      expect(settings.latencyWidgetShowLoss, isFalse);
      expect(settings.latencyWidgetNode1Uuid, isNull);
    });

    test('round-trips through JSON and can clear picks', () {
      const settings = AppSettings(
        latencyWidgetMode: LatencyWidgetMode.overview,
        latencyWidgetMetric: LatencyWidgetMetric.tail,
        latencyWidgetShowLoss: true,
        latencyWidgetServerId: 's1',
        latencyWidgetNode1Uuid: 'a',
        latencyWidgetNode1Name: 'DMIT',
        latencyWidgetNode2Uuid: 'b',
        latencyWidgetNode2Name: 'VMRack',
      );
      final restored = AppSettings.fromJson(settings.toJson());
      expect(restored.latencyWidgetMode, LatencyWidgetMode.overview);
      expect(restored.latencyWidgetMetric, LatencyWidgetMetric.tail);
      expect(restored.latencyWidgetShowLoss, isTrue);
      expect(restored.latencyWidgetNode1Name, 'DMIT');
      expect(restored.latencyWidgetNode2Uuid, 'b');

      final cleared = restored.copyWith(
        latencyWidgetNode1Uuid: null,
        latencyWidgetNode1Name: null,
      );
      expect(cleared.latencyWidgetNode1Uuid, isNull);
      expect(cleared.latencyWidgetNode2Uuid, 'b');
    });

    test('legacy JSON without widget fields still parses', () {
      final restored = AppSettings.fromJson(const {'compactCards': true});
      expect(restored.latencyWidgetMode, LatencyWidgetMode.dualLatency);
    });
  });
}
