package com.vicenav.preview

import android.app.Activity
import android.app.AlertDialog
import android.os.Bundle
import android.content.Context
import android.content.Intent
import android.media.MediaPlayer
import android.media.AudioAttributes
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.graphics.drawable.ColorDrawable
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
    private external fun routeNative(segments:FloatArray,ax:Float,ay:Float,bx:Float,by:Float):FloatArray?
    fun route(segments:FloatArray,a:Pair<Float,Float>,b:Pair<Float,Float>):FloatArray = if(nativeAvailable)try{routeNative(segments,a.first,a.second,b.first,b.second)?:FloatArray(0)}catch(_:Throwable){FloatArray(0)}else FloatArray(0)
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
        val cell=when {zoom>=48f->2f;zoom>=24f->4f;zoom>=12f->8f;zoom>=6f->16f;zoom>=3f->32f;zoom>=1.5f->64f;else->100f}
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
        if(selected in 0 until n && mask.getOrNull(selected)?.toInt()==1 && inside(selected))out.add(selected)
        return out.toIntArray()
    }
}
data class Place(val id:String,val name:String,val type:String,val kind:String,val area:String,val desc:String,val x:Float,val y:Float,val rgb:Int=0x66eeee,val icon:String="•",val shot:String="",val tags:List<String> = emptyList()) {
    val detailCategory:String get() {
        if(id.startsWith("gas-station-"))return "Gas stations"
        if(kind=="towatm"||id.startsWith("atm-")||id.startsWith("towable-atm-"))return "ATMs"
        if(kind=="personal")return "Personal pins"
        return id.substringBeforeLast("-",kind).replace("-"," ").split(" ").joinToString(" "){it.replaceFirstChar{c->c.uppercaseChar()}}
    }
}
data class District(val name:String,val x:Float,val y:Float)
class MapBatch(source: org.json.JSONObject) {
    val color = source.getInt("rgb") or Color.BLACK
    val minZoom = source.getDouble("minZoom").toFloat()
    val weight = source.getDouble("width").toFloat()
    val path = Path()
    val bounds = RectF()
    init {
        path.fillType = Path.FillType.EVEN_ODD
        val lines = source.getJSONArray("lines")
        for (i in 0 until lines.length()) {
            val row = lines.getJSONArray(i)
            path.moveTo(row.getDouble(0).toFloat(), row.getDouble(1).toFloat())
            for (j in 2 until row.length() step 2) {
                path.lineTo(row.getDouble(j).toFloat(), row.getDouble(j+1).toFloat())
            }
            if (weight == 0f) path.close()
        }
        path.computeBounds(bounds, true)
        bounds.inset(-1f, -1f)
    }
}

class DayTile(o:JSONObject){
    val z=o.getInt("z")
    val file=o.getString("file")
    val x=o.getDouble("x").toFloat()
    val y=o.getDouble("y").toFloat()
    val size=o.getDouble("size").toFloat()
    val rect=RectF(x,y,x+size,y+size)
}
class Building(o:JSONObject){
    val key=o.getString("key")
    val rise=o.getDouble("rise").toFloat()
    val cx=o.getDouble("cx").toFloat()
    val cy=o.getDouble("cy").toFloat()
    val radius=o.getDouble("radius").toFloat()
    val rings=o.getJSONArray("rings").let{rows->List(rows.length()){i->
        val a=rows.getJSONArray(i);FloatArray(a.length()){a.getDouble(it).toFloat()}
    }}
    val ids=o.getJSONArray("ids").let{a->List(a.length()){a.getInt(it)}}
}
data class World(val tiles:List<DayTile>,val buildings:List<Building>,val detail:List<MapBatch>,val land:List<FloatArray>,val roads:List<FloatArray>,val labels:List<District>,val points:List<Place>) {
    companion object {
        fun load(context:Context):World {
            val data=JSONObject(context.assets.open("map.json").bufferedReader().use{it.readText()})
            fun lines(key:String):List<FloatArray> = data.getJSONArray(key).let{ a -> List(a.length()){i->val row=a.getJSONArray(i);FloatArray(row.length()*2){j->row.getJSONArray(j/2).getDouble(j%2).toFloat()}} }
            val l=data.getJSONArray("labels")
            val p=data.getJSONArray("points")
            val detail = data.getJSONArray("detail")
            val tiles=data.getJSONArray("tiles")
            val blocks=data.getJSONArray("buildings")
            return World(List(tiles.length()){DayTile(tiles.getJSONObject(it))},List(blocks.length()){Building(blocks.getJSONObject(it))},List(detail.length()){ MapBatch(detail.getJSONObject(it)) },lines("land"),lines("roads"),List(l.length()){i->l.getJSONObject(i).let{District(it.optString("name"),it.getDouble("x").toFloat(),it.getDouble("y").toFloat())}},List(p.length()){i->p.getJSONObject(i).let{Place(it.getString("id"),it.getString("name"),it.getString("type"),it.optString("kind"),it.optString("area"),it.optString("desc"),it.getDouble("x").toFloat(),it.getDouble("y").toFloat(),it.getInt("rgb"),it.getString("icon"),it.optString("shot"),it.getJSONArray("tags").let{a->List(a.length()){j->a.getString(j)}})}})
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
    private var customStart:Pair<Float,Float>?=null
    private var routeCoordinates=FloatArray(0)
    private var routeBusy=false
    private val favorites=mutableSetOf<String>()
    private var photoTarget:String?=null
    private fun photoFile(id:String)=java.io.File(java.io.File(filesDir,"LocationPhotos").apply{mkdirs()},id.replace("/","_")+".jpg")
    private var miniRadio:LinearLayout?=null
    private var radioTitle:TextView?=null
    private var radioArtist:TextView?=null
    private var radioArt:ImageView?=null
    private var radioPlay:TextView?=null
    private var miniSeek:SeekBar?=null
    private var miniScrub=false
    private var radioScreen:AlertDialog?=null
    private var radioRender:(()->Unit)?=null
    private val radioHandler=Handler(Looper.getMainLooper())
    private val radioTick=object:Runnable{override fun run(){radioRender?.invoke();if(!miniScrub){miniSeek?.max=RadioEngine.duration.coerceAtLeast(1);miniSeek?.progress=RadioEngine.position};radioHandler.postDelayed(this,500)}}
    private val done=mutableSetOf<String>()
    private var selected=-1
    private var filters=mutableSetOf("All")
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
        RadioEngine.init(this)
        RadioEngine.listener={refreshRadio();radioRender?.invoke()}
        radioHandler.post(radioTick)
        window.statusBarColor=NIGHT;window.navigationBarColor=NIGHT
        setContentView(FrameLayout(this).apply{setBackgroundColor(NIGHT);addView(text("Loading offline map…",18f),FrameLayout.LayoutParams(-2,-2,Gravity.CENTER))})
        Thread {
            val loaded=try { World.load(applicationContext) } catch(e:Exception) { null }
            runOnUiThread {
                if(isDestroyed || isFinishing)return@runOnUiThread
                if(loaded==null || loaded.points.isEmpty()) {setContentView(text("Map unavailable. Reinstall the verified preview.",18f));return@runOnUiThread}
                val custom=mutableListOf<Place>();try{val list=JSONArray(getSharedPreferences("preview",MODE_PRIVATE).getString("pins","[]") ?: "[]");for(i in 0 until list.length()){val item=list.getJSONObject(i);custom.add(Place(item.getString("id"),item.getString("name"),"custom","personal","Personal","Saved personal location",item.getDouble("x").toFloat(),item.getDouble("y").toFloat()))}}catch(_:Exception){}
                world=loaded.copy(points=loaded.points+custom)
                showMap()
            }
        }.start()
    }
    private fun showMap(){
        done.addAll(getSharedPreferences("preview",MODE_PRIVATE).getStringSet("completed",emptySet())?:emptySet())
        favorites.addAll(getSharedPreferences("preview",MODE_PRIVATE).getStringSet("favorites",emptySet())?:emptySet())
        val root=FrameLayout(this).apply{setBackgroundColor(NIGHT);setOnApplyWindowInsetsListener{v,insets->v.setPadding(0,insets.systemWindowInsetTop,0,insets.systemWindowInsetBottom);insets}}
        map=WorldView(this,world,done,::openBuilding){i->select(i)}
        root.addView(map,FrameLayout.LayoutParams(-1,-1))
        val top=LinearLayout(this).apply{orientation=LinearLayout.VERTICAL;setPadding(dp(14f),dp(10f),dp(14f),0)}
        val header=LinearLayout(this).apply{gravity=Gravity.CENTER_VERTICAL}
        val brand=LinearLayout(this).apply{orientation=LinearLayout.VERTICAL;addView(text("VICENAV",27f,PINK,true));addView(text("LEONIDA • DAY",11f,AQUA,true))}
        header.addView(brand,LinearLayout.LayoutParams(0,-2,1f));header.addView(action("Search"){search()});header.addView(action("Progress"){progress()})
        top.addView(header)
        filterBar=LinearLayout(this).apply{setPadding(0,dp(12f),0,0)}
        top.addView(HorizontalScrollView(this).apply{isHorizontalScrollBarEnabled=false;addView(filterBar)});updateFilters()
        root.addView(top,FrameLayout.LayoutParams(-1,-2,Gravity.TOP))
        val controls=LinearLayout(this).apply{orientation=LinearLayout.VERTICAL;gravity=Gravity.END}
        var modeControl:TextView?=null
        for((label,callback) in listOf<Pair<String,()->Unit>>("+" to {map.zoomBy(1.35f)},"−" to {map.zoomBy(1/1.35f)},"↻" to {map.rotate()},"⌖" to {map.reset()},"3D" to {map.toggleTilt()})){
            controls.addView(action(label,click=callback).apply{setPadding(0,0,0,0);if(label=="3D")modeControl=this
                setOnClickListener{callback();modeControl?.text=if(map.isTilted())"2D" else "3D"}},LinearLayout.LayoutParams(dp(54f),dp(48f)).apply{bottomMargin=dp(8f)})
        }
        controls.addView(action("Pin"){addPin()},LinearLayout.LayoutParams(dp(54f),dp(48f)))
        controls.addView(action("A"){customStart=map.centerPoint();routeStart=-1;routeEnd=-1;routeCoordinates=FloatArray(0);map.setRoute(customStart,null,routeCoordinates);updateFilters();if(selected>=0)select(selected)},LinearLayout.LayoutParams(dp(54f),dp(48f)))
        root.addView(controls,FrameLayout.LayoutParams(-2,-2,Gravity.END or Gravity.CENTER_VERTICAL).apply{rightMargin=dp(12f)})
        val bottom=LinearLayout(this).apply{orientation=LinearLayout.VERTICAL;setPadding(dp(14f),0,dp(14f),dp(8f))}
        detail=LinearLayout(this).apply{orientation=LinearLayout.VERTICAL;background=bg(PANEL,26f);setPadding(dp(18f),dp(14f),dp(18f),dp(16f));visibility=View.GONE}
        bottom.addView(object:ScrollView(this@MainActivity){
            override fun onMeasure(w:Int,h:Int){
                super.onMeasure(w,View.MeasureSpec.makeMeasureSpec((resources.displayMetrics.heightPixels*0.54f).toInt(),View.MeasureSpec.AT_MOST))
            }
        }.apply{addView(detail)},LinearLayout.LayoutParams(-1,-2))
        val mini=LinearLayout(this).apply{gravity=Gravity.CENTER_VERTICAL;setPadding(dp(10f),dp(8f),dp(10f),dp(8f));background=bg(PANEL,18f);setOnClickListener{radio()}}
        miniRadio=mini
        radioArt=ImageView(this).apply{scaleType=ImageView.ScaleType.CENTER_CROP;setImageResource(android.R.drawable.ic_media_play)}
        mini.addView(radioArt,LinearLayout.LayoutParams(dp(44f),dp(44f)))
        val words=LinearLayout(this).apply{orientation=LinearLayout.VERTICAL;setPadding(dp(10f),0,0,0);setOnClickListener{radio()}}
        radioTitle=text("Vice Radio",16f,Color.WHITE,true).apply{maxLines=1};radioArtist=text("Drop or import music",12f,Color.LTGRAY).apply{maxLines=1}
        words.addView(radioTitle);words.addView(radioArtist);miniSeek=SeekBar(this).apply{max=1;progressTintList=android.content.res.ColorStateList.valueOf(PINK);setOnSeekBarChangeListener(object:SeekBar.OnSeekBarChangeListener{override fun onStartTrackingTouch(b:SeekBar){miniScrub=true};override fun onStopTrackingTouch(b:SeekBar){RadioEngine.seekTo(b.progress);miniScrub=false};override fun onProgressChanged(b:SeekBar,value:Int,fromUser:Boolean){}})};words.addView(miniSeek,LinearLayout.LayoutParams(-1,dp(26f)));mini.addView(words,LinearLayout.LayoutParams(0,-2,1f))
        radioPlay=action("Play"){RadioEngine.toggle()};mini.addView(radioPlay)
        mini.setOnDragListener{_,event->handleDrop(event)}
        bottom.addView(mini,LinearLayout.LayoutParams(-1,-2));refreshRadio()
        bottom.addView(text("Open GTA 6 Map • CC BY 4.0",11f,Color.LTGRAY).apply{gravity=Gravity.CENTER;setPadding(0,dp(8f),0,0);setOnClickListener{AlertDialog.Builder(this@MainActivity).setTitle("Map attribution").setMessage("Open GTA 6 Map contributors • CC BY 4.0 https://creativecommons.org/licenses/by/4.0/ • Adapted roads and surfaces. https://github.com/fbritoferreira/gta6. Community data, not official game assets; accuracy is not guaranteed.").setPositiveButton("OK",null).show()}})
        root.addView(bottom,FrameLayout.LayoutParams(-1,-2,Gravity.BOTTOM))
        setContentView(root)
    }
    private var showBlocks=true
    private fun updateFilters(){
        filterBar.removeAllViews()
        val first=listOf("All","None","Screenshots","Inside buildings")
        val kinds=first+(world.points.flatMap{it.tags+it.detailCategory}.toSet()-first.toSet()).sorted()
        filterBar.addView(action(if("All" in filters)"Filters" else if(filters.isEmpty())"None" else "${filters.size} filters"){
            val pending=filters.toMutableSet()
            val layout=LinearLayout(this).apply{orientation=LinearLayout.VERTICAL}
            val layer=CheckBox(this).apply{text="Show building layer";isChecked=showBlocks}
            val search=EditText(this).apply{hint="Search districts, shops and activities";isSingleLine=true}
            val list=ListView(this).apply{choiceMode=ListView.CHOICE_MODE_MULTIPLE}
            layout.addView(layer);layout.addView(search);layout.addView(list,LinearLayout.LayoutParams(-1,dp(325f)))
            var visible=kinds
            fun syncChecks(){
                visible.forEachIndexed{i,t->list.setItemChecked(i,t in pending || (t=="None" && pending.isEmpty()))}
            }
            fun refresh(query:String){
                visible=kinds.filter{it.contains(query,true)}
                list.clearChoices()
                list.adapter=ArrayAdapter(this,android.R.layout.simple_list_item_multiple_choice,visible)
                syncChecks()
            }
            list.setOnItemClickListener{_,_,pos,_->
                val key=visible[pos]
                when(key){
                    "All"->{pending.clear();pending.add("All")}
                    "None"->pending.clear()
                    else->{pending.remove("All");if(!pending.add(key))pending.remove(key)}
                }
                syncChecks()
            }
            search.addTextChangedListener(object:TextWatcher{
                override fun beforeTextChanged(s:CharSequence?,start:Int,count:Int,after:Int){}
                override fun onTextChanged(s:CharSequence?,start:Int,before:Int,count:Int){refresh(s.toString())}
                override fun afterTextChanged(s:Editable?){}
            })
            refresh("")
            AlertDialog.Builder(this).setTitle("Map filters").setView(layout)
                .setPositiveButton("Apply"){_,_->filters=pending;selected=-1;showBlocks=layer.isChecked;map.showBlocks=showBlocks;map.setFilter(filters);detail.visibility=View.GONE;updateFilters()}
                .setNegativeButton("Cancel",null).show()
        },LinearLayout.LayoutParams(-2,-2).apply{rightMargin=dp(7f)})
        filterBar.addView(action("♫ Radio"){radio()})
        filterBar.addView(action("Tracker"){tracker()})
        if(routeStart>=0 || customStart!=null)filterBar.addView(action("Clear A/B"){routeStart=-1;routeEnd=-1;customStart=null;routeCoordinates=FloatArray(0);routeBusy=false;map.setRoute(null,null,routeCoordinates);updateFilters();if(selected>=0)select(selected)})
    }
    private var buildingDialog:AlertDialog?=null
    private var currentBuilding:Building?=null
    private val shots=java.util.concurrent.Executors.newFixedThreadPool(3)
    private fun enlarge(image:ImageView){
        image.setOnClickListener {
            val picture=image.drawable ?: return@setOnClickListener
            val dialog=android.app.Dialog(this,android.R.style.Theme_Black_NoTitleBar_Fullscreen)
            val frame=FrameLayout(this)
            val full=ImageView(this).apply{setImageDrawable(picture);scaleType=ImageView.ScaleType.FIT_CENTER}
            frame.addView(full,FrameLayout.LayoutParams(-1,-1))
            val pinch=ScaleGestureDetector(this,object:ScaleGestureDetector.SimpleOnScaleGestureListener(){
                override fun onScale(detector:ScaleGestureDetector):Boolean{
                    full.scaleX=(full.scaleX*detector.scaleFactor).coerceIn(1f,5f);full.scaleY=full.scaleX
                    if(full.scaleX==1f){full.translationX=0f;full.translationY=0f}
                    return true
                }
            })
            val drag=GestureDetector(this,object:GestureDetector.SimpleOnGestureListener(){
                override fun onDown(e:MotionEvent)=true
                override fun onDoubleTap(e:MotionEvent):Boolean{
                    full.scaleX=if(full.scaleX>1f)1f else 2.5f;full.scaleY=full.scaleX
                    full.translationX=0f;full.translationY=0f;return true
                }
                override fun onScroll(start:MotionEvent?,e:MotionEvent,dx:Float,dy:Float):Boolean{
                    if(!pinch.isInProgress){
                        val x=full.width*(full.scaleX-1)/2;val y=full.height*(full.scaleY-1)/2
                        full.translationX=(full.translationX-dx).coerceIn(-x,x)
                        full.translationY=(full.translationY-dy).coerceIn(-y,y)
                    };return true
                }
            })
            frame.setOnTouchListener{_,e->pinch.onTouchEvent(e);drag.onTouchEvent(e);true}
            frame.addView(action("Done"){dialog.dismiss()},FrameLayout.LayoutParams(-2,-2,Gravity.END or Gravity.TOP))
            dialog.setContentView(frame);dialog.show()
        }
    }
    private fun screenshot(parent:LinearLayout,place:Place){
        if(!place.shot.startsWith("https://gta6.fbritoferreira.com/screenshots/"))return
        val image=ImageView(this).apply{
            contentDescription=place.name+" screenshot"
            scaleType=ImageView.ScaleType.FIT_CENTER
            enlarge(this)
        }
        parent.addView(image,LinearLayout.LayoutParams(-1,dp(245f)))
        shots.execute {
            val bmp=runCatching{
                java.net.URL(place.shot).openConnection().apply{connectTimeout=6000;readTimeout=9000}.getInputStream().use{BitmapFactory.decodeStream(it)}
            }.getOrNull()
            runOnUiThread{if(bmp!=null)image.setImageBitmap(bmp) else image.visibility=View.GONE}
        }
    }
    private fun openBuilding(b:Building){
        buildingDialog?.dismiss()
        currentBuilding=b
        val box=LinearLayout(this).apply{orientation=LinearLayout.VERTICAL;setPadding(24,16,24,16);setBackgroundColor(NIGHT)}
        box.addView(text("Community footprint • estimated height",14f,AQUA))
        for(i in b.ids){
            val place=world.points[i]
            box.addView(action(place.name){buildingDialog?.dismiss();select(i)})
            screenshot(box,place)
        }
        repeat(4){n->
            val key=b.key+"-"+n
            val f=photoFile(key)
            if(f.exists())box.addView(ImageView(this).apply{setImageBitmap(BitmapFactory.decodeFile(f.path));enlarge(this)},LinearLayout.LayoutParams(-1,dp(245f)))
            box.addView(action((if(f.exists())"Replace" else "Attach")+" screenshot "+(n+1)){
                photoTarget=key
                startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT).apply{type="image/*";addCategory(Intent.CATEGORY_OPENABLE)},102)
            })
        }
        buildingDialog=AlertDialog.Builder(this).setTitle("Building").setView(ScrollView(this).apply{addView(box)}).setPositiveButton("Done",null).show()
    }
    private fun select(i:Int,recenter:Boolean=false){
        selected=if(i in world.points.indices)i else -1;map.select(selected,recenter)
        if(selected<0){detail.visibility=View.GONE;return}
        val p=world.points[i];detail.removeAllViews();detail.visibility=View.VISIBLE
        val header=LinearLayout(this).apply{gravity=Gravity.CENTER_VERTICAL}
        header.addView(text(p.name,22f,Color.WHITE,true),LinearLayout.LayoutParams(0,-2,1f))
        header.addView(action("×"){select(-1)});detail.addView(header)
        detail.addView(text(p.area.ifBlank{p.type},14f,AQUA))
        screenshot(detail,p)
        if(photoFile(p.id).exists()){detail.addView(ImageView(this).apply{scaleType=ImageView.ScaleType.FIT_CENTER;setImageBitmap(BitmapFactory.decodeFile(photoFile(p.id).path));enlarge(this)},LinearLayout.LayoutParams(-1,dp(245f)))}
        detail.addView(action("Add photo"){photoTarget=p.id;startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT).apply{type="image/*";addCategory(Intent.CATEGORY_OPENABLE)},102)})
        detail.addView(action(if(p.id in favorites)"★ Saved" else "☆ Save place"){if(!favorites.add(p.id))favorites.remove(p.id);getSharedPreferences("preview",MODE_PRIVATE).edit().putStringSet("favorites",favorites.toSet()).apply();select(i)})
        detail.addView(text(p.desc,14f,Color.LTGRAY).apply{setPadding(0,dp(10f),0,dp(10f));maxLines=3})
        val route=LinearLayout(this)
        route.addView(action("Set A"){routeStart=i;routeEnd=-1;customStart=null;routeCoordinates=FloatArray(0);routeBusy=false;map.setRoute(p.x to p.y,null,routeCoordinates);updateFilters();select(i)},LinearLayout.LayoutParams(0,-2,1f))
        if((routeStart>=0 || customStart!=null) && routeStart!=i)route.addView(action("Set B"){calculateRoute(i)},LinearLayout.LayoutParams(0,-2,1f))
        detail.addView(route)
        if(routeEnd>=0)detail.addView(text(if(routeBusy)"Finding road…" else if(routeCoordinates.isEmpty())"No connected community road guide" else "Community road guide · approximate",12f,Color.LTGRAY))
        detail.addView(action(if(done.contains(p.id))"Undo completion" else "Mark complete",true){
            if(!done.add(p.id))done.remove(p.id)
            getSharedPreferences("preview",MODE_PRIVATE).edit().putStringSet("completed",done.toSet()).apply()
            map.invalidate();select(i)
        },LinearLayout.LayoutParams(-1,-2))
        detail.animate().cancel();detail.alpha=1f;detail.translationY=0f
    }
    private fun addPin(){val input=EditText(this).apply{hint="Location name";isSingleLine=true};val center=map.centerPoint();AlertDialog.Builder(this).setTitle("Add personal pin at map center").setView(input).setPositiveButton("Add"){_,_->val name=input.text.toString().trim().take(80);if(name.isNotEmpty()){val pin=Place("personal-"+java.util.UUID.randomUUID(),name,"custom","personal","Personal","Saved personal location",center.first,center.second);world=world.copy(points=world.points+pin);val list=JSONArray();world.points.filter{it.kind=="personal"}.forEach{list.put(JSONObject().put("id",it.id).put("name",it.name).put("x",it.x.toDouble()).put("y",it.y.toDouble()))};getSharedPreferences("preview",MODE_PRIVATE).edit().putString("pins",list.toString()).apply();showMap();select(world.points.lastIndex,true)}}.setNegativeButton("Cancel",null).show()}
    private fun source():Pair<Float,Float>?=customStart ?: world.points.getOrNull(routeStart)?.let{it.x to it.y}
    private fun calculateRoute(i:Int){
        val a=source() ?: return;val p=world.points.getOrNull(i) ?: return;val b=p.x to p.y
        routeEnd=i;routeCoordinates=FloatArray(0);routeBusy=true;map.setRoute(a,b,routeCoordinates);select(i)
        Thread{
            val segments=world.roads.flatMap{line->(0 until (line.size-2) step 2).flatMap{j->listOf(line[j],line[j+1],line[j+2],line[j+3])}}.toFloatArray()
            val route=NativeCore.route(segments,a,b)
            runOnUiThread{if(!isDestroyed && routeEnd==i && source()==a){routeCoordinates=route;routeBusy=false;map.setRoute(a,b,route);if(selected==i)select(i)}}
        }.start()
    }
    private fun tracker(){
        val options=arrayOf("Missions","Collectibles","Saved places","Personal pins")
        AlertDialog.Builder(this).setTitle("Tracker").setItems(options){_,choice->
            val wrap=LinearLayout(this).apply{orientation=LinearLayout.VERTICAL;setPadding(dp(16f),0,dp(16f),0)}
            val input=EditText(this).apply{hint="Search "+options[choice]};val list=ListView(this)
            wrap.addView(input);wrap.addView(list,LinearLayout.LayoutParams(-1,dp(360f)))
            val dlg=AlertDialog.Builder(this).setTitle(options[choice]).setView(wrap).setPositiveButton("Done",null).create()
            fun refresh(){val q=input.text.toString();val results=world.points.indices.filter{i->val p=world.points[i];(when(choice){0->p.type.contains("mission",true);1->p.type.contains("collectible",true);2->p.id in favorites;else->p.kind=="personal"}) && p.name.contains(q,true)}.take(300)
                list.adapter=ArrayAdapter(this,android.R.layout.simple_list_item_1,results.map{val p=world.points[it];(if(p.id in done)"✓ " else "○ ")+p.name+" · "+p.detailCategory})
                list.setOnItemClickListener{_,_,position,_->dlg.dismiss();results.getOrNull(position)?.let{select(it,true)}}
            }
            input.addTextChangedListener(object:TextWatcher{override fun beforeTextChanged(s:CharSequence?,start:Int,count:Int,after:Int){};override fun onTextChanged(s:CharSequence?,start:Int,before:Int,count:Int){refresh()};override fun afterTextChanged(s:Editable?){}})
            refresh();dlg.show()
        }.setNegativeButton("Close",null).show()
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
        radioTitle?.text=RadioEngine.title.ifBlank{"Vice Radio"}
        radioArtist?.text=if(RadioEngine.title.isBlank())"Drop or import music" else RadioEngine.artist
        radioArt?.apply{RadioEngine.artwork?.let{setImageBitmap(it)} ?: setImageResource(android.R.drawable.ic_media_play)}
        miniSeek?.visibility=if(RadioEngine.title.isBlank())View.GONE else View.VISIBLE
        radioPlay?.apply{text=if(RadioEngine.playing)"Pause" else "Play";isEnabled=RadioEngine.tracks.isNotEmpty()}
    }
    private fun handleDrop(event:DragEvent):Boolean{
        when(event.action){
            DragEvent.ACTION_DRAG_STARTED->return event.clipDescription?.hasMimeType("audio/*")==true || event.clipDescription?.hasMimeType("video/*")==true || event.clipDescription?.hasMimeType("text/uri-list")==true || event.clipDescription?.hasMimeType("application/octet-stream")==true
            DragEvent.ACTION_DROP->{
                val permission=requestDragAndDropPermissions(event)
                val clip=event.clipData ?: return false
                val uris=(0 until clip.itemCount).mapNotNull{clip.getItemAt(it).uri}
                if(uris.isEmpty()){permission?.release();return false}
                RadioEngine.importFiles(uris){permission?.release()};return true
            }
            else->return true
        }
    }
    private fun mediaPicker(){startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT).apply{addCategory(Intent.CATEGORY_OPENABLE);type="*/*";putExtra(Intent.EXTRA_MIME_TYPES,arrayOf("audio/*","video/*"));putExtra(Intent.EXTRA_ALLOW_MULTIPLE,true)},100)}
    private fun time(ms:Int)=String.format(java.util.Locale.US,"%d:%02d",ms/60000,(ms/1000)%60)
    private fun radio(){
        if(radioScreen?.isShowing==true)return
        val scroll=ScrollView(this)
        val wrap=LinearLayout(this).apply{orientation=LinearLayout.VERTICAL;setPadding(dp(18f),dp(12f),dp(18f),dp(12f));gravity=Gravity.CENTER_HORIZONTAL}
        scroll.addView(wrap)
        val media=FrameLayout(this).apply{background=bg(PANEL,18f)}
        val cover=ImageView(this).apply{scaleType=ImageView.ScaleType.FIT_CENTER;setImageResource(android.R.drawable.ic_media_play)}
        media.addView(cover,FrameLayout.LayoutParams(-1,-1))
        val video=SurfaceView(this).apply{visibility=View.GONE;holder.addCallback(object:SurfaceHolder.Callback{override fun surfaceCreated(h:SurfaceHolder){RadioEngine.setSurface(h.surface)};override fun surfaceChanged(h:SurfaceHolder,format:Int,width:Int,height:Int){};override fun surfaceDestroyed(h:SurfaceHolder){RadioEngine.setSurface(null)}})}
        media.addView(video,FrameLayout.LayoutParams(-1,-1));wrap.addView(media,LinearLayout.LayoutParams(-1,dp(240f)))
        val title=text("",23f,Color.WHITE,true).apply{maxLines=2};val info=text("",14f,Color.LTGRAY);val tag=text("",12f,AQUA);wrap.addView(title);wrap.addView(info);wrap.addView(tag)
        val stamp=text("0:00",12f,Color.LTGRAY);wrap.addView(stamp)
        val seek=SeekBar(this).apply{max=1;progressTintList=android.content.res.ColorStateList.valueOf(PINK);thumbTintList=android.content.res.ColorStateList.valueOf(PINK)}
        var scrubbing=false
        seek.setOnSeekBarChangeListener(object:SeekBar.OnSeekBarChangeListener{override fun onStartTrackingTouch(bar:SeekBar){scrubbing=true};override fun onStopTrackingTouch(bar:SeekBar){RadioEngine.seekTo(bar.progress);scrubbing=false};override fun onProgressChanged(bar:SeekBar,value:Int,fromUser:Boolean){if(fromUser)stamp.text=time(value)+" / "+time(RadioEngine.duration)}})
        wrap.addView(seek,LinearLayout.LayoutParams(-1,-2))
        val controls=LinearLayout(this).apply{gravity=Gravity.CENTER}
        val shuffle=action("Shuffle"){RadioEngine.shuffle=!RadioEngine.shuffle;radioRender?.invoke()}
        controls.addView(shuffle,LinearLayout.LayoutParams(0,-2,1f));controls.addView(action("‹"){RadioEngine.previous()},LinearLayout.LayoutParams(0,-2,1f))
        val play=action("Play",true){RadioEngine.toggle()};controls.addView(play,LinearLayout.LayoutParams(0,-2,1.3f))
        controls.addView(action("›"){RadioEngine.next()},LinearLayout.LayoutParams(0,-2,1f))
        val repeat=action("Repeat"){RadioEngine.repeatTrack=!RadioEngine.repeatTrack;radioRender?.invoke()};controls.addView(repeat,LinearLayout.LayoutParams(0,-2,1f))
        wrap.addView(controls,LinearLayout.LayoutParams(-1,-2))
        val imports=LinearLayout(this);imports.addView(action("Import audio",true){mediaPicker()},LinearLayout.LayoutParams(0,-2,1f))
        val changeCover=action("Change cover"){startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT).apply{addCategory(Intent.CATEGORY_OPENABLE);type="image/*"},101)}
        imports.addView(changeCover,LinearLayout.LayoutParams(0,-2,1f));wrap.addView(imports,LinearLayout.LayoutParams(-1,-2))
        val drop=action("Drop audio or video here"){mediaPicker()};drop.setOnDragListener{_,event->handleDrop(event)};wrap.addView(drop,LinearLayout.LayoutParams(-1,-2))
        val queueTitle=text("Queue",18f,Color.WHITE,true);wrap.addView(queueTitle)
        wrap.addView(action("Playlists"){val choices=listOf("All media")+RadioEngine.playlists.keys.sorted()+listOf("Save queue as playlist");AlertDialog.Builder(this).setTitle("Playlists").setItems(choices.toTypedArray()){_,which->when(which){0->RadioEngine.startPlaylist(null);choices.lastIndex->{val input=EditText(this).apply{hint="Playlist name"};AlertDialog.Builder(this).setTitle("Save playlist").setView(input).setPositiveButton("Save"){_,_->RadioEngine.savePlaylist(input.text.toString())}.setNegativeButton("Cancel",null).show()};else->RadioEngine.startPlaylist(choices[which])}}.setNegativeButton("Close",null).show()})
        val queue=LinearLayout(this).apply{orientation=LinearLayout.VERTICAL};wrap.addView(queue,LinearLayout.LayoutParams(-1,-2))
        var signature=""
        radioRender={
            title.text=RadioEngine.title.ifBlank{"Your music, your route"};info.text=RadioEngine.artist+" · "+RadioEngine.album;tag.text=RadioEngine.error ?: RadioEngine.tags
            cover.visibility=if(RadioEngine.video)View.GONE else View.VISIBLE;video.visibility=if(RadioEngine.video)View.VISIBLE else View.GONE
            RadioEngine.artwork?.let{cover.setImageBitmap(it)} ?: cover.setImageResource(android.R.drawable.ic_media_play)
            changeCover.isEnabled=RadioEngine.index>=0
            if(!scrubbing){seek.max=RadioEngine.duration.coerceAtLeast(1);seek.progress=RadioEngine.position;stamp.text=time(RadioEngine.position)+" / "+time(RadioEngine.duration)}
            seek.isEnabled=RadioEngine.duration>0;play.text=if(RadioEngine.playing)"Pause" else "Play"
            shuffle.setTextColor(if(RadioEngine.shuffle)AQUA else Color.WHITE);repeat.setTextColor(if(RadioEngine.repeatTrack)AQUA else Color.WHITE)
            drop.text=if(RadioEngine.importing)"Importing…" else "Drop audio or video here"
            val nextSignature=RadioEngine.tracks.joinToString{it.id}+"|"+RadioEngine.index
            if(nextSignature!=signature){
                signature=nextSignature;queue.removeAllViews()
                RadioEngine.tracks.forEachIndexed{i,t->
                    val row=LinearLayout(this);row.addView(action((if(i==RadioEngine.index)"♫ " else "▶ ")+t.name,i==RadioEngine.index){if(i==RadioEngine.index)RadioEngine.toggle() else RadioEngine.select(i)},LinearLayout.LayoutParams(0,-2,1f))
                    if(i!=RadioEngine.index)row.addView(action("−"){RadioEngine.remove(i)})
                    queue.addView(row,LinearLayout.LayoutParams(-1,-2))
                }
            }
        }
        radioRender?.invoke()
        radioScreen=AlertDialog.Builder(this).setTitle("Vice Radio").setView(scroll).setPositiveButton("Done",null).create().also{dialog->dialog.setOnDismissListener{radioRender=null;radioScreen=null;RadioEngine.setSurface(null)};dialog.show();dialog.window?.setLayout(-1,-1)}
    }
    @Deprecated("Native document result")
    override fun onActivityResult(requestCode:Int,resultCode:Int,data:Intent?){
        super.onActivityResult(requestCode,resultCode,data)
        if(resultCode!=RESULT_OK||data==null)return
        if(requestCode==102){val id=photoTarget;val uri=data.data;if(id!=null&&uri!=null){try{val image=contentResolver.openInputStream(uri)?.use{BitmapFactory.decodeStream(it)} ?: throw Exception("Invalid image");photoFile(id).outputStream().use{image.compress(Bitmap.CompressFormat.JPEG,85,it)};if(id.startsWith("b-"))currentBuilding?.let{openBuilding(it)} else if(selected>=0)select(selected)}catch(_:Exception){Toast.makeText(this,"Unable to import photo",Toast.LENGTH_SHORT).show()}};photoTarget=null;return}
        if(requestCode==101){data.data?.let{RadioEngine.changeCover(it)};return}
        if(requestCode!=100)return
        val uris=mutableListOf<Uri>();data.data?.let{uris.add(it)};data.clipData?.let{clip->for(i in 0 until clip.itemCount)clip.getItemAt(i).uri?.let{uris.add(it)}}
        RadioEngine.importFiles(uris.distinct())
    }
    override fun onDestroy(){shots.shutdownNow();buildingDialog?.dismiss();radioHandler.removeCallbacks(radioTick);RadioEngine.listener=null;radioScreen?.dismiss();RadioEngine.setSurface(null);super.onDestroy()}
    private fun progress(){val total=world.points.size;AlertDialog.Builder(this).setTitle("Your progress").setMessage("${done.size} / $total locations completed\n\nSaved locally. Manual tracking; no PlayStation account sync.").setPositiveButton("Done",null).show()}
}

private class WorldView(context:Context,private val world:World,private val done:Set<String>,private val onBuilding:(Building)->Unit,private val onSelect:(Int)->Unit):View(context){
    private val p=Paint(Paint.ANTI_ALIAS_FLAG)
    private val xy=FloatArray(world.points.size*2){i->if(i%2==0)world.points[i/2].x else world.points[i/2].y}
    private var mask=ByteArray(world.points.size){1}
    private var centerX=600f;private var centerY=500f;private var zoom=1f;private var selected=-1
    private var indices=IntArray(0)
    private var tilted=false;private fun pitch()=if(tilted)0.58f else 1f
    private var bearing=0f;private var routeA:Pair<Float,Float>?=null;private var routeB:Pair<Float,Float>?=null;private var route=FloatArray(0)
    private var multiTouch=false;private var previousAngle:Float?=null
    private val d=resources.displayMetrics.density
    private fun scale()=min(width/1200f,height/1000f)*zoom*0.88f
    private fun cosA()=cos(bearing*PI.toFloat()/180f)
    private fun sinA()=sin(bearing*PI.toFloat()/180f)
    private fun sx(x:Float,y:Float)=((x-centerX)*cosA()-(y-centerY)*sinA())*scale()+width/2f
    private fun sy(x:Float,y:Float)=((x-centerX)*sinA()+(y-centerY)*cosA())*scale()*pitch()+height/2f
    private val landPaths=world.land.map{line(it,true)}
    private val tileCache=android.util.LruCache<String,Bitmap>(24)
    private val tilePaint=Paint(Paint.FILTER_BITMAP_FLAG)
    private val hits=mutableListOf<Pair<Building,Region>>()
    private fun drawBuildings(canvas:Canvas,s:Float){
        hits.clear()
        if(!showBlocks || zoom<4f)return
        val clip=Region(0,0,width,height)
        val visible=world.buildings.filter{b->
            val margin=(b.radius+b.rise)*s
            val x=sx(b.cx,b.cy);val y=sy(b.cx,b.cy)
            x>= -margin && x<=width+margin && y>= -margin && y<=height+margin
        }.map{b->b to b.rings.first().let{r->(r.indices step 2).maxOf{i->sy(r[i],r[i+1])}}}.sortedBy{it.second}
        val lift=if(tilted)s*((zoom-4)/5).coerceIn(0f,1f) else 0f
        p.style=Paint.Style.FILL
        if(lift>0f)for((b,_) in visible){
            val shadow=Path().apply{fillType=Path.FillType.EVEN_ODD}
            for(r in b.rings){
                for(i in r.indices step 2){
                    val x=sx(r[i],r[i+1])+b.rise*lift*0.34f
                    val y=sy(r[i],r[i+1])+b.rise*lift*0.145f
                    if(i==0)shadow.moveTo(x,y)else shadow.lineTo(x,y)
                }
                shadow.close()
            }
            p.color=0x33000000;canvas.drawPath(shadow,p)
        }
        for((b,_) in visible){
            val h=b.rise*lift*0.815f
            val region=Region()
            val roof=Path().apply{fillType=Path.FillType.EVEN_ODD}
            for(r in b.rings){
                var x=sx(r[0],r[1]);var y=sy(r[0],r[1])
                roof.moveTo(x,y-h)
                for(i in 2 until r.size step 2){
                    val u=sx(r[i],r[i+1]);val v=sy(r[i],r[i+1])
                    roof.lineTo(u,v-h)
                    if(h>0 && u<x){
                        val wall=Path().apply{moveTo(x,y);lineTo(u,v);lineTo(u,v-h);lineTo(x,y-h);close()}
                        p.color=if(v<y)0xff8c8fb0.toInt() else 0xff45476b.toInt()
                        canvas.drawPath(wall,p)
                        region.op(Region().apply{setPath(wall,clip)},Region.Op.UNION)
                    }
                    x=u;y=v
                }
                roof.close()
            }
            if(tilted){p.color=0xffdbd6ed.toInt();canvas.drawPath(roof,p)}
            p.style=Paint.Style.STROKE;p.strokeWidth=0.7f*d;p.color=0x66000000;canvas.drawPath(roof,p);p.style=Paint.Style.FILL
            region.op(Region().apply{setPath(roof,clip)},Region.Op.UNION)
            if(!region.isEmpty)hits.add(b to region)
        }
    }
    private fun line(a:FloatArray,closed:Boolean)=Path().apply{if(a.size>=2){moveTo(a[0],a[1]);for(i in 2 until a.size step 2)lineTo(a[i],a[i+1]);if(closed)close()}}
    private val pinch=ScaleGestureDetector(context,object:ScaleGestureDetector.SimpleOnScaleGestureListener(){override fun onScale(detector:ScaleGestureDetector):Boolean{zoomBy(detector.scaleFactor,detector.focusX,detector.focusY);return true}})
    private val gesture=GestureDetector(context,object:GestureDetector.SimpleOnGestureListener(){
        override fun onDown(e:MotionEvent)=true
        override fun onScroll(e1:MotionEvent?,e2:MotionEvent,dx:Float,dy:Float):Boolean{if(!multiTouch && !pinch.isInProgress && scale().isFinite() && scale()>0f && dx.isFinite() && dy.isFinite()){centerX=(centerX+(dx*cosA()+dy/pitch()*sinA())/scale()).coerceIn(-100f,1300f);centerY=(centerY+(-dx*sinA()+dy/pitch()*cosA())/scale()).coerceIn(-100f,1100f);invalidate()};return true}
        override fun onSingleTapUp(e:MotionEvent):Boolean{if(multiTouch)return true
            val id=indices.minByOrNull{val point=world.points[it];hypot(sx(point.x,point.y)-e.x,sy(point.x,point.y)-e.y)}
            if(id!=null && hypot(sx(world.points[id].x,world.points[id].y)-e.x,sy(world.points[id].x,world.points[id].y)-e.y)<9*d){
                onSelect(id);performClick();return true
            }
            for((block,area) in hits.asReversed())if(area.contains(e.x.toInt(),e.y.toInt())){onBuilding(block);performClick();return true}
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
        zoom=(zoom*mult).coerceIn(0.35f,72f)
        val delta=1/old-1/scale()
        centerX=(centerX+(dx*cosA()+dy/pitch()*sinA())*delta).coerceIn(-100f,1300f)
        centerY=(centerY+(-dx*sinA()+dy/pitch()*cosA())*delta).coerceIn(-100f,1100f)
        invalidate()
    }
    fun rotate(){bearing=(bearing+45f)%360f;invalidate()}
    fun centerPoint()=centerX to centerY
    fun setRoute(a:Pair<Float,Float>?,b:Pair<Float,Float>?,points:FloatArray){routeA=a;routeB=b;route=points;invalidate()}
    fun reset(){centerX=600f;centerY=500f;zoom=1f;bearing=0f;tilted=false;invalidate()}
    fun isTilted()=tilted
    fun toggleTilt(){
        if(!tilted && zoom<4 && selected<0 && routeA==null){centerX=686.5f;centerY=432f;zoom=44f}
        tilted=!tilted;invalidate()
    }
    var showBlocks=true
    fun setFilter(kinds:Set<String>){
        val districts=kinds.filter{it.startsWith("District · ")}.toSet()
        val types=kinds-districts-setOf("Screenshots","Inside buildings")
        mask=ByteArray(world.points.size){i->
            val point=world.points[i]
            val tags=point.tags
            val ok="All" in kinds || (kinds.isNotEmpty() &&
                (districts.isEmpty() || tags.any{it in districts}) &&
                ("Screenshots" !in kinds || "Screenshots" in tags) &&
                ("Inside buildings" !in kinds || "Inside buildings" in tags) &&
                (types.isEmpty() || point.detailCategory in types || tags.any{it in types}))
            if(ok)1 else 0
        }
        hits.clear();selected=-1;invalidate()
    }
    fun select(i:Int,recenter:Boolean=false){selected=if(i in world.points.indices)i else -1;if(selected>=0 && recenter){zoom=max(24f,zoom);centerX=world.points[selected].x;centerY=world.points[selected].y};invalidate()}
    override fun onDraw(canvas:Canvas){
        super.onDraw(canvas);canvas.drawColor(Color.rgb(20,31,46))
        val s=scale();if(!s.isFinite() || s<=0f)return
        canvas.save();canvas.translate(width/2f,height/2f);canvas.scale(1f,pitch());canvas.rotate(bearing);canvas.scale(s,s);canvas.translate(-centerX,-centerY)
        val view=RectF(canvas.clipBounds)
        val level=if(zoom>9f)2 else 0
        for(t in world.tiles)if(t.z==level && RectF.intersects(view,t.rect)){
            val bmp=tileCache.get(t.file) ?: context.assets.open(t.file).use{stream->
                BitmapFactory.decodeStream(stream)?.also{tileCache.put(t.file,it)}
            } ?: continue
            canvas.drawBitmap(bmp,null,t.rect,tilePaint)
        }
        canvas.restore()
        drawBuildings(canvas,s)
        p.style=Paint.Style.FILL;p.color=0x99222144.toInt();p.textSize=10*d;p.textAlign=Paint.Align.CENTER
        if(zoom>=1.5f)world.labels.forEach{canvas.drawText(it.name.uppercase(),sx(it.x,it.y),sy(it.x,it.y),p)}
        val start=routeA
        if(start!=null){
            val ax=sx(start.first,start.second);val ay=sy(start.first,start.second);val end=routeB
            if(end!=null){val bx=sx(end.first,end.second);val by=sy(end.first,end.second)
                if(route.size>=2){
                    val guide=Path().apply{moveTo(sx(route[0],route[1]),sy(route[0],route[1]));for(i in 2 until route.size step 2)lineTo(sx(route[i],route[i+1]),sy(route[i],route[i+1]))}
                    p.color=PINK;p.style=Paint.Style.STROKE;p.strokeWidth=4*d;p.strokeJoin=Paint.Join.ROUND;p.strokeCap=Paint.Cap.ROUND;canvas.drawPath(guide,p);p.color=AQUA;p.strokeWidth=2*d;p.pathEffect=DashPathEffect(floatArrayOf(5*d,5*d),0f);canvas.drawLine(ax,ay,sx(route[0],route[1]),sy(route[0],route[1]),p);canvas.drawLine(sx(route[route.size-2],route.last()),sy(route[route.size-2],route.last()),bx,by,p);p.pathEffect=null;p.style=Paint.Style.FILL
                }
                p.color=PINK;p.textSize=14*d;canvas.drawText("B",bx,by-12*d,p)
            }
            p.color=AQUA;p.textSize=14*d;canvas.drawText("A",ax,ay-12*d,p)
        }
        val dx=(abs(cosA())*width+abs(sinA())*height/pitch())/(2*s);val dy=(abs(sinA())*width+abs(cosA())*height/pitch())/(2*s)
        indices=NativeCore.visible(xy,mask,centerX-dx-15,centerY-dy-15,centerX+dx+15,centerY+dy+15,zoom,selected)
        val occupied=ArrayList<Pair<Float,Float>>()
        if(selected in indices){val point=world.points[selected];occupied.add(sx(point.x,point.y) to sy(point.x,point.y))}
        indices=indices.filter{i->val point=world.points[i];val x=sx(point.x,point.y);val y=sy(point.x,point.y);if(i==selected)true else if(x<(-20*d)||y<(-20*d)||x>width+20*d||y>height+20*d||occupied.any{hypot(it.first-x,it.second-y)<20*d})false else{occupied.add(x to y);true}}.toIntArray()
        indices.forEach{i->val point=world.points[i];val x=sx(point.x,point.y);val y=sy(point.x,point.y);val active=i==selected;val r=(if(active)11f else if(zoom>=3)6f else 4f)*d
            val color=if(done.contains(point.id))Color.GREEN else (Color.BLACK or point.rgb)
            if(active){p.color=(color and 0xFFFFFF) or 0x44000000;canvas.drawCircle(x,y,19*d,p)}
            p.color=color;canvas.drawCircle(x,y,r,p)
            if(active||zoom>=3){p.color=NIGHT;p.textSize=if(active)14*d else 8*d;val symbol=point.icon;canvas.drawText(if(done.contains(point.id))"✓" else symbol,x,y+p.textSize/3,p)}
        }
    }
}
