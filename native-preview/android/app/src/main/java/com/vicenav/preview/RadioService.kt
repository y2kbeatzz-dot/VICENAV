package com.vicenav.preview

import android.app.*
import android.content.*
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.media.*
import android.media.session.MediaSession
import android.media.session.PlaybackState
import android.net.Uri
import android.os.*
import android.provider.OpenableColumns
import android.view.Surface
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.util.UUID

data class RadioTrack(val id:String,val file:String,val name:String)
object RadioEngine {
    lateinit var context:Context
        private set
    private lateinit var dir:File
    val tracks=mutableListOf<RadioTrack>()
    val playlists=linkedMapOf<String,List<String>>()
    var activePlaylist:String?=null
        private set
    private fun order():List<Int> = activePlaylist?.let{playlists[it]}?.mapNotNull{id->tracks.indexOfFirst{it.id==id}.takeIf{it>=0}} ?: tracks.indices.toList()
    var index=-1
        private set
    var title=""
        private set
    var artist=""
        private set
    var album=""
        private set
    var tags=""
        private set
    var artwork:Bitmap?=null
        private set
    var video=false
        private set
    var shuffle=false
    var repeatTrack=false
    var error:String?=null
        private set
    var importing=false
        private set
    var listener:(()->Unit)?=null
    private var player:MediaPlayer?=null
    private var prepared=false
    private var surface:Surface?=null
    val playing get()=prepared && (player?.isPlaying==true)
    val duration get()=if(prepared)player?.duration?.coerceAtLeast(0) ?: 0 else 0
    val position get()=if(prepared)player?.currentPosition?.coerceAtLeast(0) ?: 0 else 0
    private val main=Handler(Looper.getMainLooper())
    fun init(c:Context){
        if(::context.isInitialized)return
        context=c.applicationContext;dir=File(context.filesDir,"ViceRadio").apply{mkdirs()}
        try {
            val a=JSONArray(context.getSharedPreferences("radio",0).getString("queue","[]") ?: "[]")
            for(i in 0 until a.length()){
                val t=a.getJSONObject(i);val track=RadioTrack(t.getString("id"),t.getString("file"),t.getString("name"))
                if(File(dir,track.file).isFile)tracks.add(track)
            }
        }catch(_:Exception){}
        try{val p=JSONObject(context.getSharedPreferences("radio",0).getString("playlists","{}") ?: "{}");p.keys().forEach{name->val ids=p.getJSONArray(name);playlists[name]=List(ids.length()){ids.getString(it)}}}catch(_:Exception){}
    }
    fun savePlaylist(name:String){val n=name.trim().take(80);if(n.isBlank())return;playlists[n]=tracks.map{it.id};val p=JSONObject();playlists.forEach{(key,ids)->p.put(key,JSONArray(ids))};context.getSharedPreferences("radio",0).edit().putString("playlists",p.toString()).apply();changed()}
    fun startPlaylist(name:String?){activePlaylist=name;order().firstOrNull()?.let{select(it)};changed()}
    private fun persist(){val a=JSONArray();tracks.forEach{a.put(JSONObject().put("id",it.id).put("file",it.file).put("name",it.name))};context.getSharedPreferences("radio",0).edit().putString("queue",a.toString()).apply()}
    private fun changed(){listener?.invoke();RadioService.instance?.refresh()}
    fun importFiles(uris:List<Uri>,finished:()->Unit={}){
        if(uris.isEmpty()){finished();return}
        importing=true;changed()
        Thread{
            val imported=ArrayList<RadioTrack>()
            for(uri in uris){
                var dest:File?=null
                try{
                    val name=context.contentResolver.query(uri,arrayOf(OpenableColumns.DISPLAY_NAME),null,null,null)?.use{if(it.moveToFirst())it.getString(0)else null} ?: "Imported media"
                    val ext=name.substringAfterLast(".","").lowercase()
                    val mime=context.contentResolver.getType(uri).orEmpty()
                    if(!mime.startsWith("audio/")&&!mime.startsWith("video/")&&ext !in listOf("mp3","m4a","aac","wav","flac","ogg","opus","mp4","mov","mkv","webm"))continue
                    val id=UUID.randomUUID().toString()
                    val file=id+"."+ext.filter{it.isLetterOrDigit()}.take(8)
                    val target=File(dir,file);dest=target
                    context.contentResolver.openInputStream(uri)?.use{input->target.outputStream().use{input.copyTo(it)}} ?: throw Exception("File unavailable")
                    if(target.length()==0L)throw Exception("Empty file")
                    imported.add(RadioTrack(id,file,name.substringBeforeLast(".")))
                }catch(_:Exception){dest?.delete()}
            }
            main.post{
                val start=tracks.size;tracks.addAll(imported);persist();importing=false
                if(imported.isNotEmpty() && (index<0 || !playing))select(start)
                if(imported.size!=uris.size)error="Some media files could not be imported."
                changed();finished()
            }
        }.start()
    }
    fun changeCover(uri:Uri){
        val track=tracks.getOrNull(index) ?: return
        Thread{
            try{
                val image=context.contentResolver.openInputStream(uri)?.use{BitmapFactory.decodeStream(it)} ?: throw Exception("Image unavailable")
                File(dir,track.id+".jpg").outputStream().use{image.compress(Bitmap.CompressFormat.JPEG,85,it)}
                main.post{if(tracks.getOrNull(index)?.id==track.id)artwork=image;changed()}
            }catch(_:Exception){main.post{error="Unable to save artwork";changed()}}
        }.start()
    }
    fun select(i:Int){
        val track=tracks.getOrNull(i) ?: return
        player?.release();player=null;prepared=false
        index=i;title=track.name;artist="Unknown artist";album="Unknown album";tags="";artwork=null;video=false;error=null
        val file=File(dir,track.file)
        val metadata=MediaMetadataRetriever()
        try{
            metadata.setDataSource(file.path)
            fun value(key:Int)=metadata.extractMetadata(key)?.trim()?.takeIf{it.isNotBlank()}
            title=value(MediaMetadataRetriever.METADATA_KEY_TITLE) ?: track.name
            artist=value(MediaMetadataRetriever.METADATA_KEY_ARTIST) ?: "Unknown artist"
            album=value(MediaMetadataRetriever.METADATA_KEY_ALBUM) ?: "Unknown album"
            tags=listOfNotNull(value(MediaMetadataRetriever.METADATA_KEY_GENRE),value(MediaMetadataRetriever.METADATA_KEY_CD_TRACK_NUMBER)?.let{"Track "+it},value(MediaMetadataRetriever.METADATA_KEY_YEAR)).joinToString(" · ")
            video=value(MediaMetadataRetriever.METADATA_KEY_HAS_VIDEO)=="yes"
            artwork=BitmapFactory.decodeFile(File(dir,track.id+".jpg").path) ?: metadata.embeddedPicture?.let{BitmapFactory.decodeByteArray(it,0,it.size)}
            if(artwork==null && video)artwork=metadata.getFrameAtTime(0)
        }catch(_:Exception){}finally{metadata.release()}
        try {
            val next=MediaPlayer()
            player=next
            next.setAudioAttributes(AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_MEDIA).setContentType(AudioAttributes.CONTENT_TYPE_MUSIC).build())
            next.setDataSource(file.path)
            next.setSurface(surface)
            next.setOnPreparedListener{p->if(player===p){prepared=true;play()}}
            next.setOnCompletionListener{if(player===it){if(repeatTrack){seekTo(0);play()}else RadioEngine.next(true)}}
            next.setOnErrorListener{p,_,_->if(player===p){prepared=false;player=null;p.release();error="This media file could not be played.";changed()};true}
            next.prepareAsync()
        }catch(_:Exception){player?.release();player=null;prepared=false;error="This media file could not be opened."}
        changed()
    }
    fun setSurface(value:Surface?){surface=value;try{player?.setSurface(value)}catch(_:Exception){}}
    fun play(){
        if(index<0){if(tracks.isNotEmpty())select(0);return}
        if(!prepared)return
        try{player?.start();if(RadioService.instance==null)context.startForegroundService(Intent(context,RadioService::class.java))}catch(_:Exception){player?.pause();error="Background playback could not start."}
        changed()
    }
    fun pause(){if(prepared)player?.pause();changed()}
    fun toggle(){if(playing)pause()else play()}
    fun seekTo(ms:Int){if(prepared)player?.seekTo(ms.coerceIn(0,duration));changed()}
    fun previous(){if(position>3000)seekTo(0)else{val order=order();val i=order.indexOf(index);if(i>0)select(order[i-1])else seekTo(0)}}
    fun next(automatic:Boolean=false){if(index<0){play();return};val order=order();val candidates=order.filter{it!=index};val i=order.indexOf(index);if(shuffle&&candidates.isNotEmpty())select(candidates.random())else if(i>=0 && i+1<order.size)select(order[i+1])else if(!automatic&&order.isNotEmpty())select(order.first())else pause()}
    fun remove(i:Int){if(i !in tracks.indices||i==index)return;val t=tracks.removeAt(i);File(dir,t.file).delete();File(dir,t.id+".jpg").delete();if(i<index)index--;persist();changed()}
    fun stop(){player?.release();player=null;prepared=false;index=-1;title="";artist="";album="";artwork=null;video=false;changed()}
}
class RadioService:Service(){
    companion object{var instance:RadioService?=null;private const val CHANNEL="vice_radio"}
    private lateinit var session:MediaSession
    override fun onCreate(){super.onCreate();instance=this;RadioEngine.init(this);getSystemService(NotificationManager::class.java).createNotificationChannel(NotificationChannel(CHANNEL,"Vice Radio playback",NotificationManager.IMPORTANCE_LOW))
        session=MediaSession(this,"ViceRadio").apply{setCallback(object:MediaSession.Callback(){override fun onPlay(){RadioEngine.play()};override fun onPause(){RadioEngine.pause()};override fun onSkipToNext(){RadioEngine.next()};override fun onSkipToPrevious(){RadioEngine.previous()};override fun onSeekTo(pos:Long){RadioEngine.seekTo(pos.coerceIn(0,Int.MAX_VALUE.toLong()).toInt())}});isActive=true}
    }
    private fun action(name:String,code:Int)=PendingIntent.getService(this,code,Intent(this,RadioService::class.java).setAction(name),PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
    private fun notification():Notification{
        val state=PlaybackState.Builder().setActions(PlaybackState.ACTION_PLAY_PAUSE or PlaybackState.ACTION_PLAY or PlaybackState.ACTION_PAUSE or PlaybackState.ACTION_SKIP_TO_NEXT or PlaybackState.ACTION_SKIP_TO_PREVIOUS or PlaybackState.ACTION_SEEK_TO).setState(if(RadioEngine.playing)PlaybackState.STATE_PLAYING else PlaybackState.STATE_PAUSED,RadioEngine.position.toLong(),if(RadioEngine.playing)1f else 0f).build()
        session.setPlaybackState(state)
        session.setMetadata(MediaMetadata.Builder().putString(MediaMetadata.METADATA_KEY_TITLE,RadioEngine.title).putString(MediaMetadata.METADATA_KEY_ARTIST,RadioEngine.artist).putString(MediaMetadata.METADATA_KEY_ALBUM,RadioEngine.album).putLong(MediaMetadata.METADATA_KEY_DURATION,RadioEngine.duration.toLong()).apply{RadioEngine.artwork?.let{putBitmap(MediaMetadata.METADATA_KEY_ALBUM_ART,it)}}.build())
        val open=PendingIntent.getActivity(this,0,Intent(this,MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        return Notification.Builder(this,CHANNEL).setSmallIcon(android.R.drawable.ic_media_play).setContentTitle(RadioEngine.title.ifBlank{"Vice Radio"}).setContentText(RadioEngine.artist).setContentIntent(open).setLargeIcon(RadioEngine.artwork).setStyle(Notification.MediaStyle().setMediaSession(session.sessionToken).setShowActionsInCompactView(0,1,2)).addAction(android.R.drawable.ic_media_previous,"Previous",action("prev",1)).addAction(if(RadioEngine.playing)android.R.drawable.ic_media_pause else android.R.drawable.ic_media_play,if(RadioEngine.playing)"Pause" else "Play",action("toggle",2)).addAction(android.R.drawable.ic_media_next,"Next",action("next",3)).addAction(android.R.drawable.ic_menu_close_clear_cancel,"Stop",action("stop",4)).setOngoing(RadioEngine.playing).build()
    }
    fun refresh(){if(::session.isInitialized)getSystemService(NotificationManager::class.java).notify(24,notification())}
    override fun onStartCommand(intent:Intent?,flags:Int,startId:Int):Int{
        startForeground(24,notification())
        when(intent?.action){"prev"->RadioEngine.previous();"next"->RadioEngine.next();"toggle"->RadioEngine.toggle();"stop"->{RadioEngine.stop();stopForeground(STOP_FOREGROUND_REMOVE);stopSelf()}}
        return START_NOT_STICKY
    }
    override fun onBind(intent:Intent?):IBinder?=null
    override fun onDestroy(){instance=null;session.release();super.onDestroy()}
}
