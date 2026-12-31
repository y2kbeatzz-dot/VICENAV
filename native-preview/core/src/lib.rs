//! Deterministic world-space marker selection. No screen-space clusters or count bubbles.
use std::collections::HashSet;

/// Coordinates are in the same 1200×1000 world space as the licensed map.
/// A fixed grid per zoom band means panning cannot change each cell's representative.
/// The selected marker always wins visually and is returned last.
pub fn visible_pins(xys: &[f32], mask: &[u8], bounds: [f32; 4], zoom: f32, selected: i32) -> Vec<i32> {
    if !zoom.is_finite() || zoom <= 0.0 || !bounds.iter().all(|v| v.is_finite()) || bounds[0] > bounds[2] || bounds[1] > bounds[3] { return Vec::new(); }
    let n = xys.len() / 2;
    let mut used = HashSet::new();
    let mut out = Vec::new();
    let cell = if zoom >= 48.0 { 2.0 } else if zoom >= 24.0 { 4.0 } else if zoom >= 12.0 { 8.0 } else if zoom >= 6.0 { 16.0 } else if zoom >= 3.0 { 32.0 } else if zoom >= 1.5 { 64.0 } else { 100.0 };
    let inside = |x: f32, y: f32| x >= bounds[0] && y >= bounds[1] && x <= bounds[2] && y <= bounds[3];
    for i in 0..n {
        if mask.get(i).copied().unwrap_or(0) == 0 { continue; }
        let (x, y) = (xys[i*2], xys[i*2+1]);
        if !x.is_finite() || !y.is_finite() { continue; }
        // Pick cell representatives before viewport culling; this prevents swapping during pan.
        if cell > 0.0 && !used.insert(((x/cell).floor() as i32, (y/cell).floor() as i32)) { continue; }
        if i as i32 != selected && inside(x,y) { out.push(i as i32); }
    }
    if selected >= 0 && (selected as usize) < n {
        let i = selected as usize;
        if mask.get(i).copied().unwrap_or(0) != 0 && inside(xys[i*2],xys[i*2+1]) { out.push(selected); }
    }
    out
}

/// Caller owns all buffers. Output capacity must not exceed allocated elements.
#[no_mangle]
pub unsafe extern "C" fn vicenav_visible_pins(xy: *const f32, mask: *const u8, n: usize, min_x: f32, min_y: f32, max_x: f32, max_y: f32, zoom: f32, selected: i32, out: *mut i32, capacity: usize) -> usize {
    if n == 0 || capacity == 0 || xy.is_null() || mask.is_null() || out.is_null() || n > isize::MAX as usize / 8 { return 0; }
    let indices = visible_pins(std::slice::from_raw_parts(xy,n*2),std::slice::from_raw_parts(mask,n),[min_x,min_y,max_x,max_y],zoom,selected);
    let len = indices.len().min(capacity);
    std::ptr::copy_nonoverlapping(indices.as_ptr(),out,len);
    len
}


/// Approximate guide over the supplied community road polylines only.
/// No edges are invented between disconnected roads, and no live GPS is used.
pub fn road_path(segments:&[f32],start:(f32,f32),end:(f32,f32))->Vec<f32>{
    use std::collections::{HashMap,BinaryHeap};
    use std::cmp::Reverse;
    if ![start.0,start.1,end.0,end.1].iter().all(|x|x.is_finite()){return vec![]}
    let mut keys=HashMap::<(i32,i32),usize>::new();
    let mut positions=Vec::<(f32,f32)>::new();
    let mut edges=Vec::<Vec<(usize,u64)>>::new();
    fn node(x:f32,y:f32,keys:&mut HashMap<(i32,i32),usize>,positions:&mut Vec<(f32,f32)>,edges:&mut Vec<Vec<(usize,u64)>>)->usize {
        let key=((x*10.).round() as i32,(y*10.).round() as i32);
        *keys.entry(key).or_insert_with(||{let i=positions.len();positions.push((key.0 as f32/10.,key.1 as f32/10.));edges.push(vec![]);i})
    }
    for v in segments.chunks_exact(4){
        if !v.iter().all(|x|x.is_finite()){continue}
        let a=node(v[0],v[1],&mut keys,&mut positions,&mut edges);
        let b=node(v[2],v[3],&mut keys,&mut positions,&mut edges);
        if a==b{continue}
        let cost=(((positions[a].0-positions[b].0).hypot(positions[a].1-positions[b].1))*1000.).round().max(1.) as u64;
        edges[a].push((b,cost));edges[b].push((a,cost));
    }
    fn nearest(p:(f32,f32),points:&[(f32,f32)])->Option<usize>{
        points.iter().enumerate().map(|(i,(x,y))|(i,(p.0-x).hypot(p.1-y))).filter(|(_,d)|*d<=35.).min_by(|a,b|a.1.total_cmp(&b.1)).map(|(i,_)|i)
    }
    let (Some(a),Some(b))=(nearest(start,&positions),nearest(end,&positions))else{return vec![]};
    let mut dist=vec![u64::MAX;positions.len()];let mut prev=vec![usize::MAX;positions.len()];
    let mut queue=BinaryHeap::new();dist[a]=0;queue.push(Reverse((0u64,a)));
    while let Some(Reverse((d,u)))=queue.pop(){if d!=dist[u]{continue}if u==b{break}for &(v,c) in &edges[u]{let next=d.saturating_add(c);if next<dist[v]{dist[v]=next;prev[v]=u;queue.push(Reverse((next,v)));}}}
    if dist[b]==u64::MAX{return vec![]}
    let mut path=vec![b];let mut current=b;while current!=a{current=prev[current];path.push(current)}path.reverse();
    path.into_iter().flat_map(|i|[positions[i].0,positions[i].1]).collect()
}
#[no_mangle]
pub unsafe extern "C" fn vicenav_road_path(segments:*const f32,len:usize,ax:f32,ay:f32,bx:f32,by:f32,out:*mut f32,capacity:usize)->usize{
    if segments.is_null()||out.is_null()||len==0||len>isize::MAX as usize/4{return 0}
    let points=road_path(std::slice::from_raw_parts(segments,len),(ax,ay),(bx,by));
    if points.len()>capacity{return 0}
    std::ptr::copy_nonoverlapping(points.as_ptr(),out,points.len());points.len()
}

#[cfg(target_os="android")]
mod android {
    use super::*;
    use jni::{JNIEnv, objects::{JObject,JFloatArray,JByteArray},sys::{jfloat,jint,jintArray,jfloatArray}};
    #[no_mangle]
    pub extern "system" fn Java_com_vicenav_preview_NativeCore_routeNative(mut env:JNIEnv,_:JObject,segments:JFloatArray,ax:jfloat,ay:jfloat,bx:jfloat,by:jfloat)->jfloatArray{
        let result=(||->jni::errors::Result<_>{
            let mut data=vec![0.;env.get_array_length(&segments)? as usize];env.get_float_array_region(&segments,0,&mut data)?;
            let path=road_path(&data,(ax,ay),(bx,by));let out=env.new_float_array(path.len() as i32)?;env.set_float_array_region(&out,0,&path)?;Ok(out.into_raw())
        })();result.unwrap_or(std::ptr::null_mut())
    }
    #[no_mangle]
    pub extern "system" fn Java_com_vicenav_preview_NativeCore_visibleNative(mut env: JNIEnv, _: JObject, xy:JFloatArray, mask:JByteArray, min_x:jfloat,min_y:jfloat,max_x:jfloat,max_y:jfloat,zoom:jfloat,selected:jint) -> jintArray {
        let result = (|| -> jni::errors::Result<_> {
            let mut points=vec![0.0;env.get_array_length(&xy)? as usize];
            env.get_float_array_region(&xy,0,&mut points)?;
            let enabled=env.convert_byte_array(mask)?;
            let picked=visible_pins(&points,&enabled,[min_x,min_y,max_x,max_y],zoom,selected);
            let array=env.new_int_array(picked.len() as i32)?;
            env.set_int_array_region(&array,0,&picked)?;
            Ok(array.into_raw())
        })();
        result.unwrap_or(std::ptr::null_mut())
    }
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test] fn pan_does_not_change_representative() {
        let xy=[10.0,10.0,20.0,20.0,100.0,100.0];
        let m=[1,1,1];
        assert_eq!(visible_pins(&xy,&m,[0.,0.,200.,200.],1.,-1),vec![0,2]);
        assert_eq!(visible_pins(&xy,&m,[15.,15.,200.,200.],1.,-1),vec![2]);
    }
    #[test] fn selecting_cell_representative_does_not_reveal_extra_pin() {
        let xy=[10.,10.,20.,20.]; let m=[1,1];
        assert_eq!(visible_pins(&xy,&m,[0.,0.,100.,100.],1.,0),vec![0]);
    }
    #[test] fn high_zoom_and_selected() {
        let xy=[10.,10.,20.,20.]; let m=[1,1];
        assert_eq!(visible_pins(&xy,&m,[0.,0.,100.,100.],12.,-1),vec![0,1]);
        assert_eq!(visible_pins(&xy,&m,[0.,0.,100.,100.],1.,1),vec![0,1]);
    }
    #[test] fn rejects_invalid_camera_and_preserves_valid_output() {
        let xy=[1.,2.,90.,90.,f32::NAN,5.]; let mask=[1,1,1];
        assert!(visible_pins(&xy,&mask,[0.,0.,100.,100.],f32::NAN,-1).is_empty());
        assert!(visible_pins(&xy,&mask,[100.,0.,0.,100.],1.,-1).is_empty());
        assert_eq!(visible_pins(&xy,&mask,[0.,0.,100.,100.],12.,999),vec![0,1]);
    }
    #[test] fn ffi_capacity_and_null_buffers() {
        let xy=[1.,2.,9.,9.]; let mask=[1,1]; let mut out=[-1,777];
        unsafe {
            assert_eq!(vicenav_visible_pins(xy.as_ptr(),mask.as_ptr(),2,0.,0.,10.,10.,12.,-1,out.as_mut_ptr(),1),1);
            assert_eq!(out,[0,777]);
            assert_eq!(vicenav_visible_pins(std::ptr::null(),mask.as_ptr(),2,0.,0.,10.,10.,12.,-1,out.as_mut_ptr(),1),0);
        }
    }
    #[test] fn hidden_selected_pin_stays_hidden() {assert!(visible_pins(&[1.,2.],&[0],[0.,0.,20.,20.],72.,0).is_empty());}
    #[test] fn route_follows_only_connected_roads(){let segments=[0.,0.,10.,0.,10.,0.,10.,10.,100.,100.,110.,100.];assert_eq!(road_path(&segments,(0.,0.),(10.,10.)),vec![0.,0.,10.,0.,10.,10.]);assert!(road_path(&segments,(0.,0.),(110.,100.)).is_empty());assert!(road_path(&segments,(500.,500.),(10.,0.)).is_empty());}
    #[test] fn filter_and_bounds() {
        assert_eq!(visible_pins(&[1.,2.,90.,90.],&[0,1],[0.,0.,50.,50.],12.,-1),Vec::<i32>::new());
    }
}
