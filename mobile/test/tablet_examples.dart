// Synthetic records shared by interaction tests and the offline tablet gallery.
// No school credentials, remote queries or registered keys.
import 'package:wust_wiki/academic.dart';
import 'package:wust_wiki/course_grade_stats_service.dart';
import 'package:wust_wiki/exam_schedule.dart';
import 'package:wust_wiki/foundation/academic_parsers.dart';

import 'foundation/academic_fixtures.dart';
import 'plan_fixture.dart';

const tabletTerm = '2026-2027-1';
const sampleCourses = [
  '高等数学',
  '大学物理',
  '数据结构',
  '大学英语',
  '工程制图',
  '计算机网络',
  '操作系统',
  '线性代数',
  '软件工程',
];

class SampleStatistics extends CourseGradeStatsService {
  @override
  Future<List<CourseGradeTarget>> directory(String keyword) async => [
    for (final (i, name) in sampleCourses.indexed)
      (courseName: name, teacherName: '示例教师 ${i + 1}'),
  ];
}

Json _item(String title, Map<String, String> fields, {Json? action}) => {
  'title': title,
  'fields': [
    for (final field in fields.entries)
      {'name': field.key, 'value': field.value},
  ],
  if (action != null) 'action': action,
};

Json _link(String label, String resource, [Json options = const {}]) => {
  'label': label,
  'resource': resource,
  'options': options,
};

class TabletSampleStore extends AcademicStore {
  TabletSampleStore() {
    token = 'local';
    initialized = true;
    gradeCourses = [
      for (final (i, name) in sampleCourses.indexed)
        {
          'name': name,
          'term': tabletTerm,
          'code': 'DEMO-${i + 1}',
          'score': '${96 - i * 2}',
          'credit': '${i % 3 + 2}',
          'point': (4 - i / 10).toStringAsFixed(1),
          'nature': i.isEven ? '必修' : '选修',
          'assessment': '考试',
        },
    ];
    acceptCache({
      'schoolYear': '2026-2027',
      'semester': 1,
      'lessons': [
        for (final (i, name) in sampleCourses.indexed)
          {
            'name': name,
            'teacher': '示例教师 ${i + 1}',
            'day': i % 5 + 1,
            'sections': '1-2',
            'weeks': '1-12',
          },
      ],
      'controls': [
        {
          'key': 'termID',
          'options': [
            {'value': tabletTerm},
          ],
        },
      ],
    }, DateTime.now().millisecondsSinceEpoch + 3600000);
    examSchedule = exams.map(ScheduledExam.fromRow).toList();
  }

  final calls = <String>[];
  final exams = [
    for (final (i, name) in sampleCourses.take(6).indexed)
      _item(name, {
        '时间':
            '${DateTime.now().add(Duration(days: i * 2 - 3)).toIso8601String().split("T").first} 09:00–11:00',
        '场地': '教三楼 ${201 + i}',
        '课程编号': 'DEMO-${i + 1}',
      }),
  ];

  @override
  Future<void> init() async {}
  @override
  Future<void> ensureExamSchedule({
    bool resume = false,
    bool force = false,
  }) async {}
  @override
  Future<Json> sendLocal(Json body) async {
    if (body['action'] == 'passkey' && body['command'] == 'status') {
      return {
        'registered': true,
        'enabled': true,
        'label': '示例设备',
        'account': '0000000',
      };
    }
    throw StateError('Unexpected local request ${body["action"]}');
  }

  @override
  Future<Json> queryService(String resource, {Json options = const {}}) async {
    calls.add(resource);
    final books = [
      for (final (i, name) in sampleCourses.take(6).indexed)
        {
          'title': '$name（第 ${i + 1} 版）',
          'dueDate': '2027-01-${11 + i}',
          'location': '示例阅览室',
        },
    ];
    final shops = [
      for (final side in ['南', '北'])
        for (int i = 1; i <= 3; i++) '${side}区 $i 号楼洗衣点',
    ];
    switch (resource) {
      case 'student':
        return parseAcademicStudent(academicStudentFixture());
      case 'credits':
        return parseAcademicCredits(academicCreditsFixture());
      case 'training-plan':
        return planFixture();
      case 'exams':
        return {'rows': exams};
      case 'second-class':
        return {
          'rows': <Json>[],
          'transcript': {
            'earnedCredits': 16,
            'evaluation': '良好',
            'categories': [
              for (final (i, n) in [
                '创新实践',
                '文化艺术',
                '志愿服务',
                '社会实践',
                '体育锻炼',
                '劳动教育',
              ].indexed)
                {
                  'name': n,
                  'earnedCredits': [3, 2, 4, 2, 1, 4][i],
                  'requiredCredits': 4,
                },
            ],
          },
        };
      case 'shuttle':
        return {
          'rows': <Json>[],
          'message': '示例班次',
          'schedule': {
            'departures': [
              for (final (a, b) in [('示例甲校区', '示例乙校区'), ('示例乙校区', '示例甲校区')])
                for (final t in ['07:30', '11:45', '13:20', '17:10'])
                  {
                    'origin': a,
                    'destination': b,
                    'departureTime': t,
                    'operatingDays': '工作日',
                    'route': '经停示例站',
                  },
            ],
          },
        };
      case 'library':
        return {
          'rows': <Json>[],
          'actions': [
            _link('账户资料', 'library-profile'),
            _link('当前借阅', 'library-loans'),
          ],
          'circulation': {
            'current': {'total': books.length, 'items': books},
            'dueSoon': {
              'total': 1,
              'items': [books.first],
            },
          },
        };
      case 'library-loans':
        return {
          'rows': <Json>[],
          'page': {'items': books},
        };
      case 'library-profile':
        return {
          'rows': <Json>[],
          'statistics': {
            'loanCount': 6,
            'fineSum': 0,
            'requestCount': 1,
            'booklistCount': 3,
          },
        };
      case 'library-search':
      case 'library-fines':
      case 'library-requests':
      case 'library-booklist':
      case 'library-booklist-books':
        return {
          if (resource == 'library-search')
            'controls': [
              {'key': 'keyword', 'label': '搜索书名', 'type': 'text'},
            ],
          'rows': [
            for (final b in books) _item(b['title']!, {'馆藏': b['location']!}),
          ],
        };
      case 'laundry-shops':
        return {
          'shopQueryArea': '示例校区',
          'shops': [
            for (final s in shops) {'name': s, 'freeMachine': 3},
          ],
          'rows': [
            for (final (i, s) in shops.indexed)
              _item(
                s,
                {},
                action: _link('查看', 'laundry-devices', {
                  'shopId': 'DEMO-$i',
                  'shopName': s,
                }),
              ),
          ],
        };
      case 'laundry-devices':
        return {
          'title': options['shopName'] ?? shops.first,
          'rows': <Json>[],
          'availableDevices': [
            for (final side in ['南', '北'])
              for (int i = 1; i < 13; i++) {'name': '${side}楼4-$i'},
          ],
        };
      case 'laundry-orders':
      case 'laundry-order':
        return {
          'rows': [
            for (final i in List.generate(
              resource == 'laundry-order' ? 1 : 5,
              (i) => i + 1,
            ))
              _item('南楼 4-$i', {
                '门店': shops.first,
                '状态': '已完成',
                '程序': '标准洗',
                '下单时间': '2026-12-${20 + i} 14:00',
                '完成时间': '2026-12-${20 + i} 14:45',
              }, action: _link('查看', 'laundry-order', {'orderId': 'demo$i'})),
          ],
        };
      case 'notices':
        return {
          'page': {'currentPage': 1, 'totalPages': 2},
          'rows': [
            for (final (i, n) in [
              '图书馆开放时间调整',
              '校内交通提示',
              '课程考试安排',
              '社团活动报名',
              '实验室开放通知',
              '选课日程',
              '公共教室使用安排',
              '校园服务指南',
            ].indexed)
              _item(
                '示例 · $n',
                {},
                action: _link('详情', 'notice-detail', {
                  'publishedDate': '2026-12-${26 - i}',
                }),
              ),
          ],
          'actions': [
            _link('下一页', 'notices', {'url': 'next'}),
          ],
        };
      case 'notice-detail':
        return {'body': '这是用于检查横屏阅读宽度的示例通知。\n\n日期、地点及安排以正式通知为准。'};
      case 'raw-schedule':
      case 'calendar':
        return {
          'rows': [
            for (final name in sampleCourses)
              _item(name, {'学期': tabletTerm, '时间': '星期一 · 第 1–2 节'}),
          ],
        };
      default:
        throw StateError('Unexpected preview service $resource');
    }
  }
}
