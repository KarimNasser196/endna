enum AppRole {
  customer('عندنا'),
  restaurant('عندنا للمطاعم'),
  admin('عندنا — لوحة الأدمن');

  const AppRole(this.title);

  final String title;
}
