package com.vicenav.preview

import android.app.Activity
import android.app.AlertDialog
import android.os.Bundle
import android.content.Context
import android.content.Intent
import android.media.MediaPlayer
import android.media.AudioAttributes
import android.graphics.*
import android.graphics.drawable.GradientDrawable
import android.view.*
import android.widget.*
import android.text.Editable
import android.text.TextWatcher
import org.json.JSONObject
import org.json.JSONArray
import kotlin.math.*

object NativeCore {
    private var nativeAvailable = try { System.loadLibrary("vicenav_core"); true } catch (e: LinkageError) { false } catch (e: SecurityException) { false }
    private external fun visibleNative(xy: FloatArray, mask: ByteArray, minX: Float, minY: Float, maxX: Float, maxY: Float, zoom: Float, selected: Int): IntArray?
    fun visible(xy:FloatArray,mask:ByteArray,minX:Float,minY:Float,maxX:Float,maxY:Float,zoom:Float,selected:Int):IntArray {
        val n=xy.size/2
        if(!listOf(minX,minY,maxX,maxY,zoom).all{it.isFinite()} || minX>maxX || minY>maxY) return IntArray(0)
        if(nativeAvailable) {
            try {
                val result=visibleNative(xy,mask,minX,minY,maxX,maxY,zoom,selected)
                if(result!=null && result.all{it in 0 until n}) return result
                nativeAvailable=false
            } catch(e:LinkageError) { nativeAvailable=false } catch(e:Exception) { nativeAvailable=false }
        }
        val cell=when {zoom>=12f->0f;zoom>=6f->8f;zoom>=3f->18f;zoom>=1.5f->36f;else->72f}
        val used=HashSet<Long>()
        val out=ArrayList<Int>()
        fun inside(i:Int):Boolean { val x=xy[i*2];val y=xy[i*2+1];return x.isFinite()&&y.isFinite()&&x>=minX&&x<=maxX&&y>=minY&&y<=maxY }
        for(i in 0 until n) {
            if(mask.getOrNull(i)?.toInt()!=1)continue
            val x=xy[2*i];val y=xy[2*i+1]
            if(!x.isFinite()||!y.isFinite())continue
            if(cell>0f) {val key=(floor(x/cell).toLong() shl 32) xor (floor(y/cell).toLong() and 0xffffffffL);if(!used.add(key))continue}
            if(i!=selected && inside(i))out.add(i)
        }
        if(selected in 0 until n && inside(selected))out.add(selected)
        return out.toIntArray()
    }
}
data class Place(val id:String,val name:String,val type:String,val kind:String,val area:String,val desc:String,val x:Float,val y:Float)
data class District(val name:String,val x:Float,val y:Float)
data class World(val land:List<FloatArray>,val roads:List<FloatArray>,val labels:List<District>,val points:List<Place>) {
    companion object {
        fun load(context:Context):World {
            val data=JSONObject(context.assets.open("map.json").bufferedReader().use{it.readText()})
            fun lines(key:String):List<FloatArray> = data.getJSONArray(key).let{ a -> List(a.length()){i->val row=a.getJSONArray(i);FloatArray(row.length()*2){j->row.getJSONArray(j/2).getDouble(j%2).toFloat()}} }
            val l=data.getJSONArray("labels")
            val p=data.getJSONArray("points")
            return World(lines("land"),lines("roads"),List(l.length()){i->l.getJSONObject(i).let{District(it.optString("name"),it.getDouble("x").toFloat(),it.getDouble("y").toFloat())}},List(p.length()){i->p.getJSONObject(i).let{Place(it.getString("id"),it.getString("name"),it.getString("type"),it.optString("kind"),it.optString("area"),it.optString("desc"),it.getDouble("x").toFloat(),it.getDouble("y").toFloat())}})
        }
    }
}
private val NIGHT=Color.rgb(11,14,25)
private val PANEL=Color.rgb(25,30,44)
private val PINK=Color.rgb(255,87,159)
private val AQUA=Color.rgb(66,224,226)

class MainActivity : Activity() {
    private lateinit var world:World
    private lateinit var map:WorldView
    private lateinit var detail:LinearLayout
    private lateinit var filterBar:LinearLayout
    private var routeStart=-1
    private var routeEnd=-1
    private var player:MediaPlayer?=null
    private var trackName:String?=null
    private var radioStatus:TextView?=null
    private var radioToggle:TextView?=null
    private var pendingPlayer:MediaPlayer?=null
    private var miniRadio:TextView?=null
    private val done=mutableSetOf<String>()
    private var selected=-1
    private var filter="All"
    private fun dp(f:Float)= (f*resources.displayMetrics.density).roundToInt()
    private fun bg(color:Int,r:Float=18f)=GradientDrawable().apply{setColor(color);cornerRadius=dp(r).toFloat()}
    private fun text(s:String,size:Float,color:Int=Color.WHITE,bold:Boolean=false)=TextView(this).apply{text=s;textSize=size;setTextColor(color);if(bold)setTypeface(Typeface.DEFAULT,Typeface.BOLD)}
    private fun action(s:String,selected:Boolean=false,click:()->Unit)=TextView(this).apply{
        text=s; textSize=14f; gravity=Gravity.CENTER;setTypeface(Typeface.DEFAULT,Typeface.BOLD);setTextColor(if(selected)NIGHT else Color.WHITE)
        background=bg(if(selected)PINK else PANEL,24f);setPadding(dp(16f),dp(12f),dp(16f),dp(12f));isClickable=true;isFocusable=true
        setOnClickListener{performHapticFeedback(HapticFeedbackConstants.CLOCK_TICK);click()}
    }
    override fun onCreate(savedInstanceState:Bundle?){
        super.onCreate(savedInstanceState)
        window.statusBarColor=NIGHT;window.navigationBarColor=NIGHT
        setContentView(FrameLayout(this).apply{setBackgroundColor(NIGHT);addView(text("Loading offline map…",18f),FrameLayout.LayoutParams(-2,-2,Gravity.CENTER))})
        Thread {
            val loaded=try { World.load(applicationContext) } catch(e:Exception) { null }
            runOnUiThread {
                if(isDestroyed || isFinishing)return@runOnUiThread
                if(loaded==null || loaded.points.isEmpty()) {setContentView(text("Map unavailable. Reinstall the verified preview.",18f));return@runOnUiThread}
                world=loaded
                showMap()
            }
        }.start()
    }
    private fun showMap(){
        done.addAll(getSharedPreferences("preview",MODE_PRIVATE).getStringSet("completed",emptySet())?:emptySet())
        val root=FrameLayout(this).apply{setBackgroundColor(NIGHT);setOnApplyWindowInsetsListener{v,insets->v.setPadding(0,insets.systemWindowInsetTop,0,insets.systemWindowInsetBottom);insets}}
        map=WorldView(this,world,done){i->select(i)}
        root.addView(map,FrameLayout.LayoutParams(-1,-1))
        val top=LinearLayout(this).apply{orientation=LinearLayout.VERTICAL;setPadding(dp(14f),dp(10f),dp(14f),0)}
        val header=LinearLayout(this).apply{gravity=Gravity.CENTER_VERTICAL}
        val brand=LinearLayout(this).apply{orientation=LinearLayout.VERTICAL;addView(text("VICENAV",27f,PINK,true));addView(text("LEONIDA • OFFLINE",11f,AQUA,true))}
        header.addView(brand,LinearLayout.LayoutParams(0,-2,1f));header.addView(action("Search"){search()});header.addView(action("Progress"){progress()})
        top.addView(header)
        filterBar=LinearLayout(this).apply{setPadding(0,dp(12f),0,0)}
        top.addView(filterBar);updateFilters()
        root.addView(top,FrameLayout.LayoutParams(-1,-2,Gravity.TOP))
        val controls=LinearLayout(this).apply{orientation=LinearLayout.VERTICAL;gravity=Gravity.END}
        for((label,callback) in listOf<Pair<String,()->Unit>>("+" to {map.zoomBy(1.35f)},"−" to {map.zoomBy(1/1.35f)},"↻" to {map.rotate()},"⌖" to {map.reset()})){
            controls.addView(action(label,click=callback),LinearLayout.LayoutParams(dp(48f),dp(48f)).apply{bottomMargin=dp(8f)})
        }
        root.addView(controls,FrameLayout.LayoutParams(-2,-2,Gravity.END or Gravity.CENTER_VERTICAL).apply{rightMargin=dp(12f)})
        val bottom=LinearLayout(this).apply{orientation=LinearLayout.VERTICAL;setPadding(dp(14f),0,dp(14f),dp(8f))}
        detail=LinearLayout(this).apply{orientation=LinearLayout.VERTICAL;background=bg(PANEL,26f);setPadding(dp(18f),dp(14f),dp(18f),dp(16f));visibility=View.GONE}
        bottom.addView(detail,LinearLayout.LayoutParams(-1,-2))
        val mini=action("♫ Vice Radio"){radio()};miniRadio=mini;mini.visibility=View.GONE;bottom.addView(mini,LinearLayout.LayoutParams(-1,-2))
        bottom.addView(text("Community map • CC BY 4.0 • preview",11f,Color.LTGRAY).apply{gravity=Gravity.CENTER;setPadding(0,dp(8f),0,0);setOnClickListener{AlertDialog.Builder(this@MainActivity).setTitle("Map attribution").setMessage("Open GTA 6 Map contributors • CC BY 4.0. https://github.com/fbritoferreira/gta6. Community data, not official game assets; accuracy is not guaranteed.").setPositiveButton("OK",null).show()}})
        root.addView(bottom,FrameLayout.LayoutParams(-1,-2,Gravity.BOTTOM))
        setContentView(root)
    }
    private fun updateFilters(){
        filterBar.removeAllViews()
        val kinds=listOf("All","None")+world.points.map{it.type}.distinct().sorted()
        filterBar.addView(action(if(filter=="All")"Filters" else filter){
            AlertDialog.Builder(this).setTitle("Map filters").setSingleChoiceItems(kinds.toTypedArray(),kinds.indexOf(filter)){dialog,which->
                filter=kinds[which];selected=-1;map.setFilter(filter);detail.visibility=View.GONE;dialog.dismiss();updateFilters()
            }.setNegativeButton("Cancel",null).show()
        },LinearLayout.LayoutParams(-2,-2).apply{rightMargin=dp(7f)})
        filterBar.addView(action("♫ Radio"){radio()})
        if(routeStart>=0)filterBar.addView(action("Clear A/B"){routeStart=-1;routeEnd=-1;map.setRoute(-1,-1);updateFilters()})
    }
    private fun select(i:Int,recenter:Boolean=false){
        selected=if(i in world.points.indices)i else -1;map.select(selected,recenter)
        if(selected<0){detail.visibility=View.GONE;return}
        val p=world.points[i];detail.removeAllViews();detail.visibility=View.VISIBLE
        val header=LinearLayout(this).apply{gravity=Gravity.CENTER_VERTICAL}
        header.addView(text(p.name,22f,Color.WHITE,true),LinearLayout.LayoutParams(0,-2,1f))
        header.addView(action("×"){select(-1)});detail.addView(header)
        detail.addView(text(p.area.ifBlank{p.type},14f,AQUA))
        detail.addView(text(p.desc,14f,Color.LTGRAY).apply{setPadding(0,dp(10f),0,dp(10f));maxLines=3})
        val route=LinearLayout(this)
        route.addView(action("Set A"){routeStart=i;routeEnd=-1;map.setRoute(routeStart,routeEnd);updateFilters();select(i)},LinearLayout.LayoutParams(0,-2,1f))
        if(routeStart>=0 && routeStart!=i)route.addView(action("Set B"){routeEnd=i;map.setRoute(routeStart,routeEnd);select(i)},LinearLayout.LayoutParams(0,-2,1f))
        detail.addView(route)
        if(routeEnd>=0)detail.addView(text("Direct guide (not road directions)",12f,Color.LTGRAY))
        detail.addView(action(if(done.contains(p.id))"Undo completion" else "Mark complete",true){
            if(!done.add(p.id))done.remove(p.id)
            getSharedPreferences("preview",MODE_PRIVATE).edit().putStringSet("completed",done.toSet()).apply()
            map.invalidate();select(i)
        },LinearLayout.LayoutParams(-1,-2))
        detail.animate().cancel();detail.alpha=1f;detail.translationY=0f
    }
    private fun search(){
        val wrap=LinearLayout(this).apply{orientation=LinearLayout.VERTICAL;setPadding(dp(16f),0,dp(16f),0)}
        val input=EditText(this).apply{hint="Search locations";isSingleLine=true}
        val list=ListView(this);wrap.addView(input);wrap.addView(list,LinearLayout.LayoutParams(-1,dp(340f)))
        val dlg=AlertDialog.Builder(this).setTitle("Explore").setView(wrap).setNegativeButton("Close",null).create()
        fun update(){val q=input.text.toString();val results=world.points.indices.asSequence().filter{world.points[it].name.contains(q,true)||world.points[it].area.contains(q,true)}.take(120).toList()
            list.adapter=ArrayAdapter(this,android.R.layout.simple_list_item_1,results.map{world.points[it].name+" • "+world.points[it].area})
            list.setOnItemClickListener{_,_,position,_->dlg.dismiss();results.getOrNull(position)?.let{select(it,true)}}}
        input.addTextChangedListener(object:TextWatcher{override fun beforeTextChanged(s:CharSequence?,start:Int,count:Int,after:Int){};override fun onTextChanged(s:CharSequence?,start:Int,before:Int,count:Int){update()};override fun afterTextChanged(s:Editable?){}})
        update();dlg.show()
    }
    private fun refreshRadio(){
        radioStatus?.text=trackName ?: "Choose an audio file"
        radioToggle?.text=if(player?.isPlaying==true)"Pause" else "Play"
        miniRadio?.apply{visibility=if(trackName==null)View.GONE else View.VISIBLE;text="♫ "+(trackName ?: "Vice Radio")+(if(player?.isPlaying==true)" • Playing" else " • Paused");maxLines=1}
    }
    private fun radio(){
        val wrap=LinearLayout(this).apply{orientation=LinearLayout.VERTICAL;setPadding(dp(18f),dp(12f),dp(18f),dp(12f))}
        val status=text(trackName ?: "Choose an audio file",19f,Color.WHITE,true);radioStatus=status;wrap.addView(status)
        val controls=LinearLayout(this)
        controls.addView(action("−15s"){player?.let{it.seekTo((it.currentPosition-15000).coerceAtLeast(0))}},LinearLayout.LayoutParams(0,-2,1f))
        val toggle=action("Play"){player?.let{if(it.isPlaying)it.pause() else it.start()};refreshRadio()};radioToggle=toggle
        controls.addView(toggle,LinearLayout.LayoutParams(0,-2,1f))
        controls.addView(action("+15s"){player?.let{it.seekTo((it.currentPosition+15000).coerceAtMost(it.duration))}},LinearLayout.LayoutParams(0,-2,1f))
        wrap.addView(controls);wrap.addView(action("Import audio",true){startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT).apply{addCategory(Intent.CATEGORY_OPENABLE);type="audio/*"},100)})
        refreshRadio()
        AlertDialog.Builder(this).setTitle("Vice Radio").setView(wrap).setPositiveButton("Done",null).show()
    }
    @Deprecated("Legacy activity result supported by native preview")
    override fun onActivityResult(requestCode:Int,resultCode:Int,data:Intent?){
        super.onActivityResult(requestCode,resultCode,data)
        val uri=data?.data ?: return
        if(requestCode!=100 || resultCode!=RESULT_OK)return
        pendingPlayer?.release();pendingPlayer=null
        try {
            val candidate=MediaPlayer();pendingPlayer=candidate
            candidate.setAudioAttributes(AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_MEDIA).setContentType(AudioAttributes.CONTENT_TYPE_MUSIC).build())
            candidate.setDataSource(this,uri)
            val name=contentResolver.query(uri,arrayOf(android.provider.OpenableColumns.DISPLAY_NAME),null,null,null)?.use{if(it.moveToFirst())it.getString(0) else null} ?: "Imported audio"
            candidate.setOnPreparedListener{ready->
                if(pendingPlayer===ready && !isDestroyed){pendingPlayer=null;player?.release();player=ready;trackName=name;ready.setOnCompletionListener{refreshRadio()};ready.start();refreshRadio()}
            }
            candidate.setOnErrorListener{failed,_,_->
                if(pendingPlayer===failed){pendingPlayer=null;failed.release()} else if(player===failed){player=null;trackName=null;failed.release();refreshRadio()}
                Toast.makeText(this,"Cannot play this audio file",Toast.LENGTH_LONG).show();true
            }
            candidate.prepareAsync()
        } catch(e:Exception){pendingPlayer?.release();pendingPlayer=null;Toast.makeText(this,"Cannot open this audio file",Toast.LENGTH_LONG).show()}
    }
    override fun onDestroy(){pendingPlayer?.release();pendingPlayer=null;player?.release();player=null;super.onDestroy()}
    private fun progress(){val total=world.points.size;AlertDialog.Builder(this).setTitle("Your progress").setMessage("${done.size} / $total locations completed\n\nSaved locally. Manual tracking; no PlayStation account sync.").setPositiveButton("Done",null).show()}
}

private class WorldView(context:Context,private val world:World,private val done:Set<String>,private val onSelect:(Int)->Unit):View(context){
    private val p=Paint(Paint.ANTI_ALIAS_FLAG)
    private val xy=FloatArray(world.points.size*2){i->if(i%2==0)world.points[i/2].x else world.points[i/2].y}
    private var mask=ByteArray(world.points.size){1}
    private var centerX=600f;private var centerY=500f;private var zoom=1f;private var selected=-1
    private var indices=IntArray(0)
    private var bearing=0f;private var routeStart=-1;private var routeEnd=-1
    private var multiTouch=false;private var previousAngle:Float?=null
    private val d=resources.displayMetrics.density
    private fun scale()=min(width/1200f,height/1000f)*zoom
    private fun cosA()=cos(bearing*PI.toFloat()/180f)
    private fun sinA()=sin(bearing*PI.toFloat()/180f)
    private fun sx(x:Float,y:Float)=((x-centerX)*cosA()-(y-centerY)*sinA())*scale()+width/2f
    private fun sy(x:Float,y:Float)=((x-centerX)*sinA()+(y-centerY)*cosA())*scale()+height/2f
    private val landPaths=world.land.map{line(it,true)}
    private val roadPaths=world.roads.map{line(it,false)}
    private fun line(a:FloatArray,closed:Boolean)=Path().apply{if(a.size>=2){moveTo(a[0],a[1]);for(i in 2 until a.size step 2)lineTo(a[i],a[i+1]);if(closed)close()}}
    private val pinch=ScaleGestureDetector(context,object:ScaleGestureDetector.SimpleOnScaleGestureListener(){override fun onScale(detector:ScaleGestureDetector):Boolean{zoomBy(detector.scaleFactor,detector.focusX,detector.focusY);return true}})
    private val gesture=GestureDetector(context,object:GestureDetector.SimpleOnGestureListener(){
        override fun onDown(e:MotionEvent)=true
        override fun onScroll(e1:MotionEvent?,e2:MotionEvent,dx:Float,dy:Float):Boolean{if(!multiTouch && !pinch.isInProgress && scale().isFinite() && scale()>0f && dx.isFinite() && dy.isFinite()){centerX=(centerX+(dx*cosA()+dy*sinA())/scale()).coerceIn(-100f,1300f);centerY=(centerY+(-dx*sinA()+dy*cosA())/scale()).coerceIn(-100f,1100f);invalidate()};return true}
        override fun onSingleTapUp(e:MotionEvent):Boolean{if(multiTouch)return true;val id=indices.minByOrNull{val point=world.points[it];hypot(sx(point.x,point.y)-e.x,sy(point.x,point.y)-e.y)}
            if(id!=null && hypot(sx(world.points[id].x,world.points[id].y)-e.x,sy(world.points[id].x,world.points[id].y)-e.y)<26*d)onSelect(id) else onSelect(-1);performClick();return true}
    })
    init{contentDescription="Offline map. Search locations from the main toolbar.";isClickable=true}
    override fun performClick():Boolean{super.performClick();return true}
    override fun onTouchEvent(e:MotionEvent):Boolean{
        if(e.actionMasked==MotionEvent.ACTION_DOWN){multiTouch=false;previousAngle=null}
        if(e.pointerCount>=2){
            multiTouch=true
            val current=atan2(e.getY(1)-e.getY(0),e.getX(1)-e.getX(0))*180f/PI.toFloat()
            if(e.actionMasked==MotionEvent.ACTION_MOVE)previousAngle?.let{bearing=(bearing+(current-it+540f)%360f-180f)%360f;invalidate()}
            previousAngle=if(e.actionMasked==MotionEvent.ACTION_POINTER_UP)null else current
        }
        pinch.onTouchEvent(e);gesture.onTouchEvent(e)
        return true
    }
    fun zoomBy(mult:Float,fx:Float=width/2f,fy:Float=height/2f){
        if(!mult.isFinite() || mult<=0f || scale()<=0f)return
        val old=scale();val dx=fx-width/2f;val dy=fy-height/2f
        zoom=(zoom*mult).coerceIn(0.65f,18f)
        val delta=1/old-1/scale()
        centerX=(centerX+(dx*cosA()+dy*sinA())*delta).coerceIn(-100f,1300f)
        centerY=(centerY+(-dx*sinA()+dy*cosA())*delta).coerceIn(-100f,1100f)
        invalidate()
    }
    fun rotate(){bearing=(bearing+45f)%360f;invalidate()}
    fun setRoute(a:Int,b:Int){routeStart=a;routeEnd=b;invalidate()}
    fun reset(){centerX=600f;centerY=500f;zoom=1f;bearing=0f;invalidate()}
    fun setFilter(kind:String){mask=ByteArray(world.points.size){if(kind=="All"||world.points[it].type==kind)1 else 0};selected=-1;invalidate()}
    fun select(i:Int,recenter:Boolean=false){selected=if(i in world.points.indices)i else -1;if(selected>=0 && recenter){centerX=world.points[selected].x;centerY=world.points[selected].y};invalidate()}
    override fun onDraw(canvas:Canvas){
        super.onDraw(canvas);canvas.drawColor(NIGHT)
        val s=scale();if(!s.isFinite() || s<=0f)return
        canvas.save();canvas.translate(width/2f,height/2f);canvas.rotate(bearing);canvas.scale(s,s);canvas.translate(-centerX,-centerY)
        p.style=Paint.Style.FILL;p.color=Color.rgb(31,49,59);landPaths.forEach{canvas.drawPath(it,p)}
        p.style=Paint.Style.STROKE;p.strokeWidth=0.7f/s;p.color=0x4442E0E2;landPaths.forEach{canvas.drawPath(it,p)}
        p.strokeWidth=(0.7f*d/s).coerceIn(0.2f,1.5f);p.color=0x33FFFFFF;roadPaths.forEach{canvas.drawPath(it,p)}
        canvas.restore();p.style=Paint.Style.FILL;p.color=0x99FFFFFF.toInt();p.textSize=10*d;p.textAlign=Paint.Align.CENTER
        if(zoom>=1.5f)world.labels.forEach{canvas.drawText(it.name.uppercase(),sx(it.x,it.y),sy(it.x,it.y),p)}
        if(routeStart in world.points.indices){
            val a=world.points[routeStart];val ax=sx(a.x,a.y);val ay=sy(a.x,a.y)
            if(routeEnd in world.points.indices){val b=world.points[routeEnd];val bx=sx(b.x,b.y);val by=sy(b.x,b.y)
                p.color=PINK;p.strokeWidth=3*d;p.pathEffect=DashPathEffect(floatArrayOf(7*d,5*d),0f);canvas.drawLine(ax,ay,bx,by,p);p.pathEffect=null;p.textSize=14*d;canvas.drawText("B",bx,by-12*d,p)}
            p.color=AQUA;p.textSize=14*d;canvas.drawText("A",ax,ay-12*d,p)
        }
        val dx=(abs(cosA())*width+abs(sinA())*height)/(2*s);val dy=(abs(sinA())*width+abs(cosA())*height)/(2*s)
        indices=NativeCore.visible(xy,mask,centerX-dx-15,centerY-dy-15,centerX+dx+15,centerY+dy+15,zoom,selected)
        indices.forEach{i->val point=world.points[i];val x=sx(point.x,point.y);val y=sy(point.x,point.y);val active=i==selected;val r=(if(active)11f else if(zoom>=3)6f else 4f)*d
            val color=if(done.contains(point.id))Color.GREEN else when(point.type.lowercase()){ "mission","missions","crime"->PINK;"collectible","collectibles"->Color.YELLOW;else->AQUA }
            if(active){p.color=(color and 0xFFFFFF) or 0x44000000;canvas.drawCircle(x,y,19*d,p)}
            p.color=color;canvas.drawCircle(x,y,r,p)
            if(active||zoom>=3){p.color=NIGHT;p.textSize=if(active)14*d else 8*d;val symbol=when(point.kind){ "food"->"♨";"hotel","safehouse","building"->"⌂";"playlist"->"♫";"card","magazine","bookswap"->"▤";"race","vehicle","stunt","transport"->"⚑";"bank"->"\$";"shop","clothing"->"▣";else->when(point.type.lowercase()){ "mission","missions"->"⚑";"collectible","collectibles"->"◆";"activities","activity"->"★";"crime"->"!";"places","service"->"⌂";else->"•" }};canvas.drawText(if(done.contains(point.id))"✓" else symbol,x,y+p.textSize/3,p)}
        }
    }
}
