package com.colibry.health.data

import android.content.Context
import android.database.sqlite.SQLiteDatabase
import android.database.sqlite.SQLiteOpenHelper

/**
 * Local, offline storage for everything the user logs. No cloud account is
 * required and nothing leaves the device unless the user exports it.
 */
class HealthDatabase(context: Context) : SQLiteOpenHelper(context, NAME, null, VERSION) {

    override fun onCreate(db: SQLiteDatabase) {
        db.execSQL(
            """CREATE TABLE steps (
                day TEXT PRIMARY KEY,
                count INTEGER NOT NULL DEFAULT 0,
                distance_m REAL NOT NULL DEFAULT 0,
                calories INTEGER NOT NULL DEFAULT 0,
                active_minutes INTEGER NOT NULL DEFAULT 0
            )"""
        )
        db.execSQL(
            """CREATE TABLE heart_rate (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                at INTEGER NOT NULL,
                bpm INTEGER NOT NULL,
                source TEXT NOT NULL DEFAULT 'manual'
            )"""
        )
        db.execSQL("CREATE INDEX heart_rate_at ON heart_rate(at)")
        db.execSQL(
            """CREATE TABLE sleep (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                start INTEGER NOT NULL,
                end INTEGER NOT NULL,
                deep INTEGER NOT NULL DEFAULT 0,
                light INTEGER NOT NULL DEFAULT 0,
                rem INTEGER NOT NULL DEFAULT 0,
                awake INTEGER NOT NULL DEFAULT 0
            )"""
        )
        db.execSQL(
            """CREATE TABLE workouts (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                type TEXT NOT NULL,
                start INTEGER NOT NULL,
                end INTEGER NOT NULL,
                distance_m REAL NOT NULL DEFAULT 0,
                calories INTEGER NOT NULL DEFAULT 0,
                avg_bpm INTEGER NOT NULL DEFAULT 0,
                max_bpm INTEGER NOT NULL DEFAULT 0,
                points TEXT NOT NULL DEFAULT ''
            )"""
        )
        db.execSQL("CREATE INDEX workouts_start ON workouts(start)")
        db.execSQL(
            """CREATE TABLE meals (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                at INTEGER NOT NULL,
                name TEXT NOT NULL,
                calories INTEGER NOT NULL,
                protein REAL NOT NULL DEFAULT 0,
                carbs REAL NOT NULL DEFAULT 0,
                fat REAL NOT NULL DEFAULT 0
            )"""
        )
        db.execSQL(
            """CREATE TABLE water (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                at INTEGER NOT NULL,
                ml INTEGER NOT NULL
            )"""
        )
        db.execSQL(
            """CREATE TABLE body (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                at INTEGER NOT NULL,
                weight REAL NOT NULL,
                body_fat REAL NOT NULL DEFAULT 0,
                waist REAL NOT NULL DEFAULT 0
            )"""
        )
        db.execSQL(
            """CREATE TABLE cycle (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                start INTEGER NOT NULL,
                end INTEGER,
                flow INTEGER NOT NULL DEFAULT 1,
                symptoms TEXT NOT NULL DEFAULT ''
            )"""
        )
        db.execSQL(
            """CREATE TABLE mindful (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                at INTEGER NOT NULL,
                minutes INTEGER NOT NULL,
                kind TEXT NOT NULL
            )"""
        )
    }

    override fun onUpgrade(db: SQLiteDatabase, oldVersion: Int, newVersion: Int) {
        // Schema 1 is the first public version; future versions migrate here.
    }

    companion object {
        const val NAME = "colibry-health.db"
        const val VERSION = 1
    }
}
