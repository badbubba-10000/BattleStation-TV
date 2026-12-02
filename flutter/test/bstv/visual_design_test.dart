import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:iptvmac/ui/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptvmac/bstv/visual_design.dart';
import 'package:iptvmac/bstv/interface_presets.dart';
import 'package:iptvmac/bstv/theme_package.dart';
import 'package:iptvmac/ui/library_screen.dart';
import '../app/harness.dart';

void main(){
  test('design settings roundtrip and reject unsafe or invalid fields',(){
    const v=VisualDesign(depth:4,posterRadius:18,phoneDensity:.9,desktopDensity:1.2);
    final saved=VisualDesign.fromJson(v.toJson());expect(saved.depth,4);expect(saved.phoneDensity,.9);
    expect(()=>VisualDesign.fromJson({'depth':double.nan}),throwsFormatException);
    expect(()=>VisualDesign.fromJson({'posterWidth':4}),throwsFormatException);
    expect(()=>VisualDesign.fromJson({'logo':'file:///private'}),throwsFormatException);
  });
  test('theme migration preserves old layout and explicit design overrides',(){
    final original=BstvInterfacePreset.all.singleWhere((preset) => preset.name == 'Netflix-inspired').buildTheme();final json=original.toJson();json['version']=7;(json['interface'] as Map).remove('design');
    final restored=BstvThemePackage.decode(jsonEncode(json));expect(restored.layoutFor(original.layouts.keys.first).toJson(),original.layoutFor(original.layouts.keys.first).toJson());
    final next=restored.withInterface(restored.interface.copyWith(design:const VisualDesign(depth:5)));expect(BstvThemePackage.decode(next.encode()).interface.design.depth,5);
  });
  test('all built-in presets resolve real surface and control styles',(){
    for(final preset in BstvInterfacePreset.all){final style=preset.buildTheme().interface;final t=style.apply(Brand.theme(Brightness.dark));expect(t.extension<VisualDesign>(),isNotNull);expect(t.cardTheme.elevation,greaterThan(0));expect(t.dialogTheme.shape,isA<RoundedRectangleBorder>());}
  });
  testWidgets('favorites has its own heading and meaningful empty state',(t)async{
    final h=await Harness.create(t,withAccount:true);await h.pumpApp(t);
    Navigator.of(t.element(find.byType(Scaffold).first)).push(MaterialPageRoute<void>(builder:(_)=>const LibraryScreen(favoritesOnly:true)));await settle(t,3);
    expect(find.text('No favorites yet'),findsOneWidget);expect(find.text('Use the star on a title to save it here.'),findsOneWidget);
    expect(t.takeException(),isNull);
    await t.pumpWidget(const SizedBox());
  });
}
