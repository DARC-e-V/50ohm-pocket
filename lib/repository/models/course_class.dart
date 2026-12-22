import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

class CourseClass {
  static const CLASS_N_SURFACE_COLOR = Color(0xFF47ABE8);
  static const CLASS_E_SURFACE_COLOR = Color(0xFFFE756C);
  static const CLASS_A_SURFACE_COLOR = Color(0xFF3BB583);

  // Basic course values as constants for easy readability
  static const CLASS_N = 1;
  static const CLASS_E = 2;
  static const CLASS_A = 3;

  // Base courses (upgrade course)
  static const COURSE_CLASS_E = {CLASS_E};
  static const COURSE_CLASS_A = {CLASS_A};
  static const COURSE_CLASS_EA = {CLASS_E, CLASS_A};
  // Full courses (entry class)
  static const COURSE_CLASS_N = {CLASS_N};
  static const COURSE_CLASS_NE = {CLASS_N, CLASS_E};
  static const COURSE_CLASS_NEA = {CLASS_N, CLASS_E, CLASS_A};

  // Stable course ID used by the bundled question index and TOCs.
  static String getCourseId(Set<int> course) {
    if (setEquals(course, CourseClass.COURSE_CLASS_N)) {
      return 'N';
    } else if (setEquals(course, CourseClass.COURSE_CLASS_NE)) {
      return 'NE';
    } else if (setEquals(course, CourseClass.COURSE_CLASS_NEA)) {
      return 'NEA';
    } else if (setEquals(course, CourseClass.COURSE_CLASS_E)) {
      return 'E';
    } else if (setEquals(course, CourseClass.COURSE_CLASS_A)) {
      return 'A';
    } else if (setEquals(course, CourseClass.COURSE_CLASS_EA)) {
      return 'EA';
    }
    throw Exception('Invalid course provided');
  }
}
