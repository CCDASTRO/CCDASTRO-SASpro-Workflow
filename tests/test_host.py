import unittest
from copy import deepcopy
from types import SimpleNamespace
import numpy as np
from ccdastro_saspro._host import Host

class HostTests(unittest.TestCase):
    def test_native_targets_copy_and_restores_selection(self):
        class Context:
            def __init__(self):
                self.original=SimpleNamespace(image=np.full((4,5,3),.2,np.float32),metadata={'OBJECT':'test'})
                self.current=self.original;self.previous=object();self.app=SimpleNamespace(mdi=SimpleNamespace(setActiveSubWindow=lambda w:setattr(self,'restored',w)))
            def get_image(self):return self.current.image
            def active_document(self):return self.current
            def active_subwindow(self):return self.previous
            def list_image_views(self):return [('source',self.original)]
            def open_new_document(self,a,metadata,name):self.current=SimpleNamespace(image=a.copy(),metadata=deepcopy(metadata));return self.current
            def run_command(self,command,preset,**kwargs):
                self.assert_target=kwargs['target_doc'] is self.current
                self.current.image*=2
        ctx=Context();host=Host(ctx);a,meta=host.read();out,_=host.native(a,meta,{'command':'stat_stretch','preset':{}})
        self.assertTrue(ctx.assert_target);self.assertIs(ctx.restored,ctx.previous)
        np.testing.assert_allclose(out,.4);np.testing.assert_allclose(ctx.original.image,.2)
        with self.assertRaises(ValueError):host.native(a,meta,{'command':'export','preset':{}})
    def test_publish_metadata_is_copy(self):
        calls=[];ctx=SimpleNamespace(open_new_document=lambda a,metadata,name:calls.append((a,metadata,name)))
        host=Host(ctx);a=np.ones((3,4),np.float32);meta={'history':['source']};host.publish(a,meta)
        calls[0][1]['history'].append('new');self.assertEqual(meta['history'],['source'])



class NewNativeToolsTests(unittest.TestCase):
    def test_srgc_requires_wcs_before_opening_copy(self):
        with self.assertRaisesRegex(ValueError, 'Plate-solve'):
            Host(None).native(np.ones((4,5), np.float32), {}, {'command':'srgc','preset':{}})

    def test_srgc_candidate_does_not_modify_input(self):
        from astropy.wcs import WCS
        wcs = WCS(naxis=2)
        wcs.wcs.ctype = ['RA---TAN', 'DEC--TAN']
        metadata = {'wcs_header': wcs.to_header()}
        source = np.full((4,5,3), .2, np.float32)
        ctx = SimpleNamespace(active_subwindow=lambda: None, list_image_views=lambda: [])
        def new_document(data, metadata, name):
            ctx.doc = SimpleNamespace(image=data, metadata=metadata)
        ctx.open_new_document = new_document
        ctx.active_document = lambda: ctx.doc
        def correct(command, preset, target_doc):
            self.assertEqual(command, 'srgc')
            self.assertIs(target_doc, ctx.doc)
            target_doc.image *= .5
        ctx.run_command = correct
        host = Host(ctx)
        result, candidate_meta = host.native(source, metadata, {'command':'srgc','preset':{}})
        np.testing.assert_array_equal(result, np.full_like(source, .1))
        np.testing.assert_array_equal(source, np.full_like(source, .2))
        self.assertIsNot(candidate_meta['wcs_header'], metadata['wcs_header'])
        ctx.run_command = lambda *args, **kwargs: None
        with self.assertRaisesRegex(RuntimeError, 'no usable correction'):
            host.native(source, metadata, {'command':'srgc','preset':{}})

    def test_halo_handoff_publishes_separate_pixels(self):
        source = np.full((4,5,3), .2, np.float32)
        ctx = SimpleNamespace(open_new_document=lambda data, metadata, name: (data, metadata, name))
        copy, _, name = Host(ctx).halo_copy(source, {})
        copy[:] = 0
        self.assertIn('Halo Blaster', name)
        np.testing.assert_array_equal(source, np.full_like(source, .2))

if __name__=='__main__':unittest.main()
