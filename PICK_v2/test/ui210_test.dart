import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pick_app/ui/activity_calendar.dart';
import 'package:pick_app/ui/sport_poster.dart';
import 'package:pick_app/ui/design.dart';
void main(){
  testWidgets('Calendar and original basketball poster fit narrow layouts in both themes',(tester)async{
    for(final brightness in [Brightness.dark,Brightness.light]){
      await tester.pumpWidget(MaterialApp(theme:pickTheme(brightness),home:Scaffold(body:Align(alignment:Alignment.topCenter,child:SizedBox(width:300,child:ListView(children:[const SportPoster(),ActivityCalendar([],now:DateTime(2026,11,29))]))))));
      await tester.pumpAndSettle();expect(tester.takeException(),isNull);expect(find.text('29'),findsOneWidget);
      await tester.ensureVisible(find.text('29'));await tester.tap(find.text('29'));await tester.pumpAndSettle();expect(find.text('Workouts'),findsWidgets);expect(tester.takeException(),isNull);await tester.tapAt(const Offset(5,5));await tester.pumpAndSettle();
    }
  });
}
