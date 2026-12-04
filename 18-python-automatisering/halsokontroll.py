"""Övning 18, uppgift 4: hälsokontrollen som ett program.

Kör:  python halsokontroll.py tjanster.json

Programmet ska
  1. läsa tjänsterna från filen som anges (eller tjanster.json om ingen anges)
  2. kontrollera alla och skriva ut rapporten
  3. spara resultatet i rapport.json
  4. avsluta med koden 0 om alla tjänster är ok, annars 1
"""
import json
import os
import sys

# Hitta automatisering.py i den här mappen, även med kursens egen Python
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from automatisering import kontrollera_alla, las_tjanster, rapport

# TODO
