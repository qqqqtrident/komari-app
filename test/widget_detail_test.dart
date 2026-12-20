import 'package:flutter_test/flutter_test.dart';
import 'package:komari_app/core/utils/widget_latency.dart';
import 'package:komari_app/data/models/app_settings.dart';
import 'package:komari_app/data/models/komari_models.dart';

void main() {
  test('detailNodeJson carries rings, capsules and carrier order', () {
    final bundle = NodeBundle(
      info: NodeInfo(
        uuid: 'u1',
        name: 'Gomami HK',
        region: 'HK',
        cpuCores: 4,
        memTotal: 1000,
        swapTotal: 500,
        diskTotal: 2000,
        expiredAt: DateTime.now().add(const Duration(days: 26, hours: 1)),
      ),
      status: const NodeStatus(
        uuid: 'u1',
        online: true,
        cpu: 4,
        ram: 100,
        ramTotal: 1000,
        swap: 40,
        swapTotal: 500,
        load1: 0.4,
        disk: 780,
        diskTotal: 2000,
        netIn: 4485,
        netOut: 6730,
        netTotalUp: 2073741824,
        netTotalDown: 2008027136,
        ping: {
          '福建移动': PingStat(taskId: '福建移动', name: '福建移动', latest: 19, avg: 20, tail: 20, loss: 0, min: 19, max: 20),
          '福建联通': PingStat(taskId: '福建联通', name: '福建联通', latest: 23, avg: 24, tail: 24, loss: 2, min: 23, max: 24),
          '福建电信': PingStat(taskId: '福建电信', name: '福建电信', latest: 29, avg: 30, tail: 30, loss: 0, min: 29, max: 30),
        },
      ),
    );
    final json = detailNodeJson(bundle, metric: LatencyWidgetMetric.latest);
    expect(json['expiry'], '27 天');
    expect(json['load_pct'], 10);
    expect(json['cpu_pct'], 4);
    expect(json['ram_pct'], 10);
    expect(json['swap_pct'], 8);
    expect(json['disk_pct'], 39);
    expect(json['up'], contains('GB'));
    final ping = json['ping'] as List;
    expect(ping.map((p) => (p as Map)['name']),
        ['福建移动', '福建联通', '福建电信']);
    expect((ping[1] as Map)['ms'], 23);
    expect((ping[1] as Map)['loss'], 2.0);
  });

  test('offline node zeroes rings and latency', () {
    final json = detailNodeJson(
      const NodeBundle(info: NodeInfo(uuid: 'u2', name: 'Down')),
      metric: LatencyWidgetMetric.latest,
    );
    expect(json['online'], isFalse);
    expect(json['cpu_pct'], 0);
    expect(json['load_text'], '--');
    expect(((json['ping'] as List).first as Map)['ms'], -1);
  });
}
