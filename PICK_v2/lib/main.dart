import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';
import 'data/repository.dart';
import 'data/store.dart';
import 'services/court_presence.dart';
import 'ui/design.dart';
import 'ui/home.dart';
import 'ui/profile.dart';
import 'ui/workouts.dart';
import 'ui/social.dart';
import 'ui/settings.dart';
import 'ui/rewards.dart';
Future<void> main()async{WidgetsFlutterBinding.ensureInitialized();try{final store=AppStore(await LocalRepository.open());await store.load();runApp(PickApp(store:store));}catch(e){runApp(const MaterialApp(home:Scaffold(body:SafeArea(child:Center(child:Padding(padding:EdgeInsets.all(24),child:Text('PICK could not load saved data. No data was reset. Restart the app; if the issue persists, preserve your app data and contact support.')))))));}}
class PickApp extends StatefulWidget{final AppStore store;const PickApp({super.key,required this.store});@override State<PickApp> createState()=>_PickAppState();}
class _PickAppState extends State<PickApp>{late final GoRouter router;late final CourtPresenceTracker courtTracker;final branchKeys=List.generate(5,(_)=>GlobalKey<NavigatorState>());final resets=List.generate(5,(_)=>ValueNotifier<int>(0));static const paths=['/home','/workouts','/competitions','/community','/profile'];@override void initState(){super.initState();final s=widget.store;courtTracker=CourtPresenceTracker(s);router=GoRouter(initialLocation:s.active==null?'/welcome':paths[s.tab],refreshListenable:s,redirect:(c,state){final auth=state.matchedLocation=='/welcome'||state.matchedLocation=='/onboarding';if(s.active==null&&!auth)return '/welcome';if(s.active!=null&&auth)return paths[s.tab];return null;},routes:[GoRoute(path:'/welcome',builder:(c,state)=>WelcomePage(s)),GoRoute(path:'/onboarding',builder:(c,state)=>ProfileEditor(s,create:true)),StatefulShellRoute.indexedStack(builder:(c,state,shell)=>PickShell(s,shell,branchKeys,resets),branches:[StatefulShellBranch(navigatorKey:branchKeys[0],routes:[GoRoute(path:'/home',builder:(c,_)=>StorePage(s,()=>HomePage(s),reset:resets[0]))]),StatefulShellBranch(navigatorKey:branchKeys[1],routes:[GoRoute(path:'/workouts',builder:(c,_)=>StorePage(s,()=>WorkoutsPage(s),reset:resets[1]),routes:[GoRoute(path:'library',builder:(c,_)=>StorePage(s,()=>CatalogPage(s)))])]),StatefulShellBranch(navigatorKey:branchKeys[2],routes:[GoRoute(path:'/competitions',builder:(c,_)=>StorePage(s,()=>CompetitionsPage(s),reset:resets[2]))]),StatefulShellBranch(navigatorKey:branchKeys[3],routes:[GoRoute(path:'/community',builder:(c,_)=>StorePage(s,()=>CommunityPage(s),reset:resets[3]))]),StatefulShellBranch(navigatorKey:branchKeys[4],routes:[GoRoute(path:'/profile',builder:(c,_)=>StorePage(s,()=>ProfilePage(s),reset:resets[4]),routes:[GoRoute(path:'rewards',builder:(c,_)=>StorePage(s,()=>RewardsPage(store:s))),GoRoute(path:'analytics',builder:(c,_)=>StorePage(s,()=>AnalyticsPage(s)))])])])]);}@override void dispose(){courtTracker.dispose();router.dispose();for(final n in resets)n.dispose();super.dispose();}@override Widget build(BuildContext c)=>ListenableBuilder(listenable:widget.store,builder:(c,_)=>MaterialApp.router(debugShowCheckedModeBanner:false,title:'PICK',theme:pickTheme(Brightness.light),darkTheme:pickTheme(Brightness.dark),themeMode:widget.store.theme,locale:widget.store.language=='system'?null:Locale(widget.store.language),supportedLocales:const [Locale('en'),Locale('ru')],localizationsDelegates:GlobalMaterialLocalizations.delegates,routerConfig:router));}
class StorePage extends StatelessWidget {
  final AppStore store; final Widget Function() page; final ValueNotifier<int>? reset;
  const StorePage(this.store,this.page,{super.key,this.reset});
  @override Widget build(BuildContext c)=>ListenableBuilder(listenable:Listenable.merge([store,if(reset!=null)reset!]),builder:(c,_)=>store.active==null?const SizedBox.shrink():KeyedSubtree(key:ValueKey((store.active,reset?.value)),child:page()));
}
class PickShell extends StatefulWidget {
  final AppStore store; final StatefulNavigationShell shell;
  final List<GlobalKey<NavigatorState>> branchKeys;final List<ValueNotifier<int>> resets;
  const PickShell(this.store,this.shell,this.branchKeys,this.resets,{super.key});
  @override State<PickShell> createState()=>_PickShellState();
}
class _PickShellState extends State<PickShell> {
  final history=<int>[]; double drag=0;bool switching=false;
  Future<void> selectTab(int next,{bool remember=true})async{
    if(switching)return;switching=true;
    try{
      final current=widget.shell.currentIndex;final nav=widget.branchKeys[current].currentState;
      // Respect PopScope in active training and in-flight screens. Never force-pop a workout.
      if(nav!=null){
        ModalRoute<dynamic>? topRoute(){ModalRoute<dynamic>? top;nav.popUntil((r){top=r is ModalRoute<dynamic>?r:null;return true;});return top;}
        for(var count=0;nav.canPop()&&count<30;count++){
          final before=topRoute();
          if(!await nav.maybePop())return;
          if(!mounted)return;
          await WidgetsBinding.instance.endOfFrame;
          if(!mounted)return;
          // A route may handle Back itself (friends subview, pause workout).
          // Continue if it now allows leaving; otherwise do not discard data.
          final after=topRoute();
          if(identical(before,after)&&after?.popDisposition==RoutePopDisposition.doNotPop)return;
        }
        if(nav.canPop())return;
      }
      if(!mounted)return;
      if(remember&&current!=next){history.add(current);if(history.length>30)history.removeAt(0);}
      widget.resets[next].value++;
      widget.shell.goBranch(next,initialLocation:true);widget.store.setTab(next);
    }finally{switching=false;}
  }
  Future<void> backGesture()async{
    if(switching)return;
    final nav=widget.branchKeys[widget.shell.currentIndex].currentState;
    if(nav!=null&&nav.canPop()){await nav.maybePop();return;}
    if(history.isNotEmpty){final previous=history.removeLast();await selectTab(previous,remember:false);}
  }
static const icons=[Icons.home_outlined,Icons.sports_basketball_outlined,Icons.emoji_events_outlined,Icons.chat_bubble_outline,Icons.person_outline];static const labels=['Home','Workouts','Competitions','Community','Profile'];@override Widget build(BuildContext c)=>Scaffold(body:SafeArea(bottom:false,child:Column(children:[Expanded(child:Stack(children:[Positioned.fill(child:widget.shell),Positioned(top:0,bottom:0,left:0,width:18,child:GestureDetector(key:const ValueKey('pick-back-edge'),behavior:HitTestBehavior.translucent,onHorizontalDragStart:(_)=>drag=0,onHorizontalDragUpdate:(d)=>drag+=d.delta.dx,onHorizontalDragEnd:(_){if(drag>56)backGesture();}))])),if(widget.store.saveError!=null)PickText(widget.store.saveError!,style:const TextStyle(color:Colors.red)),Padding(padding:const EdgeInsets.fromLTRB(20,8,20,10),child:Container(height:62,decoration:BoxDecoration(color:panelColor(c),borderRadius:BorderRadius.circular(40),border:Border.all(color:lineColor(c))),child:Row(children:List.generate(5,(i){final active=i==widget.shell.currentIndex;return Expanded(child:Semantics(selected:active,button:true,label:tr(c,labels[i]),child:Tooltip(message:tr(c,labels[i]),child:InkWell(borderRadius:BorderRadius.circular(30),onTap:()=>selectTab(i),child:Center(child:AnimatedContainer(duration:const Duration(milliseconds:180),width:49,height:46,decoration:BoxDecoration(borderRadius:BorderRadius.circular(40),gradient:active?const LinearGradient(colors:[orange,orangeDeep]):null,boxShadow:active?[BoxShadow(color:orange.withOpacity(.45),blurRadius:12)]:null),child:Icon(icons[i],color:active?Colors.white:Theme.of(c).colorScheme.onSurface,size:25)))))));})))),SizedBox(height:MediaQuery.paddingOf(c).bottom)])));}
class WelcomePage extends StatelessWidget{final AppStore store;const WelcomePage(this.store,{super.key});@override Widget build(BuildContext c)=>Scaffold(body:SafeArea(child:PageScroll(children:[gap(28),const PickText('PICK',style:TextStyle(fontSize:44,fontWeight:FontWeight.w900,letterSpacing:2)),gap(18),Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const OrangeIcon(Icons.sports_basketball,size:72),gap(18),heading('Make every shot count.'),gap(),const PickText('Your personal basketball training companion.'),gap(),subtitle(c,'Development build • optional private cloud account.')])),gap(20),FilledButton(onPressed:()=>c.go('/onboarding'),child:const PickText('Create local player')),if(store.profiles.isNotEmpty)...[section('Choose a saved profile'),for(final p in store.profiles)tile(c,Icons.person_outline,p.profile.name,'${p.workouts.length} workouts',onTap:()=>store.switchProfile(p.profile.id))],section('Cloud sign-in'),const Panel(child:PickText('Create or select a local player, then open Profile → Settings → Account to register or sign in by email. Apple and Google are not connected.'))])));}
