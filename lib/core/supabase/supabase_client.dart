import 'package:supabase_flutter/supabase_flutter.dart';

// Access the Supabase client anywhere in the app via this getter.
SupabaseClient get supabase => Supabase.instance.client;
