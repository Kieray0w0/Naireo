import bpy, sys, pathlib
path=pathlib.Path(sys.argv[-2]); out=pathlib.Path(sys.argv[-1]); out.mkdir(exist_ok=True)
s=bpy.context.scene
s.sequence_editor_create()
strip=s.sequence_editor.strips.new_movie('Reference',str(path),1,1)
e=strip.elements[0]; print('VIDEO',e.orig_width,e.orig_height,strip.fps,strip.frame_duration,flush=True)
s.render.fps=round(strip.fps);s.render.fps_base=s.render.fps/strip.fps
s.render.resolution_x=e.orig_width;s.render.resolution_y=e.orig_height;s.render.resolution_percentage=max(5,min(100,round(52000/max(e.orig_width,e.orig_height))))
s.render.image_settings.file_format='JPEG';s.render.image_settings.quality=85;s.view_settings.view_transform='Standard'
s.render.resolution_percentage=100
indices=[60,120,350,420,528,658]
for f in indices:
    s.frame_set(f);s.render.filepath=str(out/('%05d.jpg'%f));bpy.ops.render.render(write_still=True)
