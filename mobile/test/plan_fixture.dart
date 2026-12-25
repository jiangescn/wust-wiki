import 'package:wust_wiki/foundation/academic_parsers.dart';

/// No user records. The two-level hour headings and the duplicated captions
/// mirror the structure of the school's Word export.
Map<String, dynamic> planFixture({
  int count = 32,
}) => parseAcademicTrainingPlan('''
<html><body><pstyle="font-family:Calibri">培养方案示例</p>
<p>一、培养目标</p><p>示例说明文字。</p>
<table><tr><td>实践类别</td><td>学分要求</td></tr><tr><td>实践课程</td><td>4</td></tr></table>
<p>课程设置总表</p><p>三、课程设置总表</p>
<table><tr>
${['课程体系', '选课组', '课程编号', '课程名称', '完成情况', '课程性质', '课程属性', '学分'].map((s) => '<th rowspan="2">$s</th>').join()}
<th colspan="5">学时分类</th><th rowspan="2">开设学期</th></tr>
<tr><th>讲课学时</th><th>实验学时</th><th>上机学时</th><th>课外实践</th><th>总学时</th></tr>
${List.generate(count, (i) {
  const samples = ['高等数学', '大学英语', '大学物理实验', '线性代数', '数据结构', '计算机网络', '操作系统', '数字逻辑'];
  final name = samples[i % samples.length];
  final credits = [4, 3, 1, 2][i % 4];
  final term = i ~/ 4 + 1;
  return '<tr><td>专业基础</td><td></td><td>DEMO-${101 + i}</td>'
      '<td>$name${i < 8 ? '' : ' $term'}</td><td>${i < 3 ? '已修' : ''}</td>'
      '<td>基础课程</td><td>${i % 5 == 4 ? '选修' : '必修'}</td><td>$credits</td>'
      '<td>${credits * 12}</td><td>${credits * 4}</td><td>0</td><td>0</td><td>${credits * 16}</td><td>$term</td></tr>';
}).join()}
</table><p>四、毕业要求</p><p>更多示例内容。</p></body></html>''');
