import 'dart:convert';
import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:xml/xml.dart';

import 'score_model.dart';

/// Parser that ingests MusicXML, compressed MusicXML (.mxl),
/// and MuseScore (.mscz / .mscx) file formats.
class MuseScoreParser {
  /// Parses bytes from either .mscz, .mxl, .musicxml, or .xml files.
  static Future<MusicalScore?> parseFromBytes(
    Uint8List bytes,
    String fileName,
  ) async {
    final lowerName = fileName.toLowerCase();

    try {
      if (lowerName.endsWith('.mscz') || lowerName.endsWith('.mxl')) {
        return _parseZipArchive(bytes, fileName);
      } else if (lowerName.endsWith('.musicxml') || lowerName.endsWith('.xml')) {
        final xmlString = utf8.decode(bytes);
        return parseMusicXmlString(xmlString, fileName);
      } else if (lowerName.endsWith('.mscx')) {
        final xmlString = utf8.decode(bytes);
        return _parseMscxString(xmlString, fileName);
      } else {
        // Attempt XML fallback
        final xmlString = utf8.decode(bytes);
        return parseMusicXmlString(xmlString, fileName);
      }
    } catch (e) {
      debugPrint('Error parsing score file $fileName: $e');
      return null;
    }
  }

  /// Parses compressed archive (.mscz or .mxl)
  static MusicalScore? _parseZipArchive(Uint8List bytes, String fileName) {
    final archive = ZipDecoder().decodeBytes(bytes);

    // Look for MusicXML or .mscx file inside
    ArchiveFile? targetXmlFile;

    for (final file in archive.files) {
      final name = file.name.toLowerCase();
      if (name.endsWith('.mscx')) {
        targetXmlFile = file;
        break;
      }
      if (name.endsWith('.musicxml') || (name.endsWith('.xml') && !name.contains('container.xml') && !name.contains('meta'))) {
        targetXmlFile = file;
      }
    }

    if (targetXmlFile == null) {
      debugPrint('No score XML found inside zip archive');
      return null;
    }

    final content = utf8.decode(targetXmlFile.content as List<int>);
    if (targetXmlFile.name.toLowerCase().endsWith('.mscx')) {
      return _parseMscxString(content, fileName);
    } else {
      return parseMusicXmlString(content, fileName);
    }
  }

  /// Parses standard MusicXML text
  static MusicalScore? parseMusicXmlString(String xmlString, String titleFallback) {
    try {
      final document = XmlDocument.parse(xmlString);
      final scoreElement = document.findAllElements('score-partwise').firstOrNull ??
          document.findAllElements('score-timewise').firstOrNull;

      if (scoreElement == null) return null;

      // Extract title & composer
      String title = titleFallback;
      String composer = 'Unknown';

      final workTitle = document.findAllElements('work-title').firstOrNull?.innerText;
      final movementTitle = document.findAllElements('movement-title').firstOrNull?.innerText;
      if (workTitle != null && workTitle.trim().isNotEmpty) {
        title = workTitle.trim();
      } else if (movementTitle != null && movementTitle.trim().isNotEmpty) {
        title = movementTitle.trim();
      }

      final creators = document.findAllElements('creator');
      final composerElem = creators.where((e) => e.getAttribute('type') == 'composer').firstOrNull ?? creators.firstOrNull;
      if (composerElem != null && composerElem.innerText.trim().isNotEmpty) {
        composer = composerElem.innerText.trim();
      }

      final measures = <ScoreMeasure>[];
      int noteIdCounter = 0;
      double currentBeat = 0.0;
      int currentDivisions = 1;
      int timeNumerator = 4;
      int timeDenominator = 4;
      ScoreClef currentClef = ScoreClef.bass;

      final part = document.findAllElements('part').firstOrNull;
      if (part == null) return null;

      final measureElements = part.findElements('measure');

      for (final mElem in measureElements) {
        final mNumber = int.tryParse(mElem.getAttribute('number') ?? '') ?? (measures.length + 1);
        final notesInMeasure = <ScoreNote>[];

        // Divisions check
        final divisionsElem = mElem.findAllElements('divisions').firstOrNull;
        if (divisionsElem != null) {
          currentDivisions = int.tryParse(divisionsElem.innerText) ?? currentDivisions;
        }

        // Time signature check
        final timeElem = mElem.findAllElements('time').firstOrNull;
        if (timeElem != null) {
          final beatsElem = timeElem.findElements('beats').firstOrNull;
          final beatTypeElem = timeElem.findElements('beat-type').firstOrNull;
          if (beatsElem != null && beatTypeElem != null) {
            timeNumerator = int.tryParse(beatsElem.innerText) ?? timeNumerator;
            timeDenominator = int.tryParse(beatTypeElem.innerText) ?? timeDenominator;
          }
        }

        // Clef check
        final clefElem = mElem.findAllElements('clef').firstOrNull;
        if (clefElem != null) {
          final sign = clefElem.findElements('sign').firstOrNull?.innerText;
          if (sign == 'F') {
            currentClef = ScoreClef.bass;
          } else if (sign == 'C') {
            currentClef = ScoreClef.tenor;
          } else if (sign == 'G') {
            currentClef = ScoreClef.treble;
          }
        }

        // Parse notes in this measure
        final noteElements = mElem.findElements('note');
        for (final nElem in noteElements) {
          final isRest = nElem.findElements('rest').isNotEmpty;
          final durationElem = nElem.findElements('duration').firstOrNull;
          int rawDuration = 1;
          if (durationElem != null) {
            rawDuration = int.tryParse(durationElem.innerText) ?? 1;
          }
          final durationBeats = rawDuration / currentDivisions.toDouble();

          int midi = 0;
          String noteName = 'R';
          int octave = 0;
          String? accidental;

          if (!isRest) {
            final pitchElem = nElem.findElements('pitch').firstOrNull;
            if (pitchElem != null) {
              final step = pitchElem.findElements('step').firstOrNull?.innerText ?? 'C';
              octave = int.tryParse(pitchElem.findElements('octave').firstOrNull?.innerText ?? '') ?? 3;
              final alter = int.tryParse(pitchElem.findElements('alter').firstOrNull?.innerText ?? '') ?? 0;

              if (alter == 1) accidental = '#';
              if (alter == -1) accidental = 'b';

              noteName = accidental != null ? '$step$accidental' : step;
              midi = _calculateMidi(step, octave, alter);
            }
          }

          final note = ScoreNote(
            id: noteIdCounter++,
            midi: midi,
            noteName: noteName,
            octave: octave,
            durationBeats: durationBeats,
            startBeat: currentBeat,
            measureNumber: mNumber,
            isRest: isRest,
            accidental: accidental,
          );

          notesInMeasure.add(note);
          currentBeat += durationBeats;
        }

        measures.add(ScoreMeasure(
          number: mNumber,
          timeSignatureNumerator: timeNumerator,
          timeSignatureDenominator: timeDenominator,
          clef: currentClef,
          notes: notesInMeasure,
        ));
      }

      return MusicalScore(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        title: title,
        composer: composer,
        measures: measures,
      );
    } catch (e) {
      debugPrint('MusicXML parsing error: $e');
      return null;
    }
  }

  /// Parses MuseScore native XML (.mscx)
  static MusicalScore? _parseMscxString(String xmlString, String titleFallback) {
    try {
      final document = XmlDocument.parse(xmlString);
      final scoreElem = document.findAllElements('Score').firstOrNull;
      if (scoreElem == null) return null;

      final measures = <ScoreMeasure>[];
      int noteIdCounter = 0;
      double currentBeat = 0.0;
      int measureNumber = 1;

      final measureElements = document.findAllElements('Measure');

      for (final mElem in measureElements) {
        final notesInMeasure = <ScoreNote>[];

        // In MuseScore MSCX, notes are in Voice -> Chord or Rest
        final voiceElem = mElem.findElements('voice').firstOrNull ?? mElem;

        for (final child in voiceElem.children) {
          if (child is! XmlElement) continue;

          if (child.name.local == 'Chord') {
            final durationType = child.findElements('durationType').firstOrNull?.innerText ?? 'quarter';
            final durationBeats = _durationStringToBeat(durationType);

            final noteElem = child.findElements('Note').firstOrNull;
            if (noteElem != null) {
              final pitchStr = noteElem.findElements('pitch').firstOrNull?.innerText;
              final midi = int.tryParse(pitchStr ?? '') ?? 50;

              final octave = (midi ~/ 12) - 1;
              final noteNames = ['C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B'];
              final noteName = noteNames[midi % 12];

              final note = ScoreNote(
                id: noteIdCounter++,
                midi: midi,
                noteName: noteName,
                octave: octave,
                durationBeats: durationBeats,
                startBeat: currentBeat,
                measureNumber: measureNumber,
                isRest: false,
              );
              notesInMeasure.add(note);
              currentBeat += durationBeats;
            }
          } else if (child.name.local == 'Rest') {
            final durationType = child.findElements('durationType').firstOrNull?.innerText ?? 'quarter';
            final durationBeats = _durationStringToBeat(durationType);

            final restNote = ScoreNote(
              id: noteIdCounter++,
              midi: 0,
              noteName: 'R',
              octave: 0,
              durationBeats: durationBeats,
              startBeat: currentBeat,
              measureNumber: measureNumber,
              isRest: true,
            );
            notesInMeasure.add(restNote);
            currentBeat += durationBeats;
          }
        }

        if (notesInMeasure.isNotEmpty) {
          measures.add(ScoreMeasure(
            number: measureNumber++,
            timeSignatureNumerator: 4,
            timeSignatureDenominator: 4,
            clef: ScoreClef.bass,
            notes: notesInMeasure,
          ));
        }
      }

      return MusicalScore(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        title: titleFallback.replaceAll('.mscz', '').replaceAll('.mscx', ''),
        composer: 'MuseScore Import',
        measures: measures,
      );
    } catch (e) {
      debugPrint('MSCX parsing error: $e');
      return null;
    }
  }

  static double _durationStringToBeat(String type) {
    switch (type.toLowerCase()) {
      case 'whole': return 4.0;
      case 'half': return 2.0;
      case 'quarter': return 1.0;
      case 'eighth': return 0.5;
      case '16th': return 0.25;
      case '32nd': return 0.125;
      default: return 1.0;
    }
  }

  static int _calculateMidi(String step, int octave, int alter) {
    int semitones = 0;
    switch (step.toUpperCase()) {
      case 'C': semitones = 0; break;
      case 'D': semitones = 2; break;
      case 'E': semitones = 4; break;
      case 'F': semitones = 5; break;
      case 'G': semitones = 7; break;
      case 'A': semitones = 9; break;
      case 'B': semitones = 11; break;
    }
    return ((octave + 1) * 12) + semitones + alter;
  }
}
