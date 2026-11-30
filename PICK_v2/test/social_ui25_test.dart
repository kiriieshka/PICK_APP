import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pick_app/ui/social_style.dart';
import 'package:pick_app/ui/design.dart';
void main(){
  test('Score uses server counts and leaves absent scores unknown',(){
    expect(scorePercent({'made':7,'attempts':10}),'70%');
    expect(scorePercent({'made':0,'attempts':10}),'0%');
    expect(scorePercent({'made':0,'attempts':0}),'—');
    expect(scorePercent(null),'—');
  });
  testWidgets('Social row opens a real callback in both themes',(tester)async{
    for(final b in [Brightness.dark,Brightness.light]){
      var taps=0;
      await tester.pumpWidget(MaterialApp(theme:pickTheme(b),home:Scaffold(body:Builder(builder:(c)=>socialRow(c,Icons.groups_outlined,'Teams',onTap:()=>taps++)))));
      await tester.tap(find.text('Teams'));await tester.pump();expect(taps,1);
      expect(tester.takeException(),isNull);
    }
  });
}
