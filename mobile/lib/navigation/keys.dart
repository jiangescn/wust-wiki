// Routes, saved shortcuts and their colors must migrate together.
const toolRedirects = {
  '/services/electricity': '/services/campus-card',
  '/study/exams': '/tools/countdown',
};
String currentToolPath(String path) => toolRedirects[path] ?? path;

enum HomePanel {
  schedule('今日课表'),
  exams('考试'),
  study('学习'),
  life('生活');

  const HomePanel(this.title);
  final String title;
}
