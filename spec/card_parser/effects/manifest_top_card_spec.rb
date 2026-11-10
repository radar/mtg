# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Manifest the top card of your library." do
  include_context "two player game"

  let(:text) do
    "Parsed Manifest Watcher {1}{W}\nCreature — Human\n" \
      "Whenever a modified creature you control dies, manifest the top card of your library.\n2/2\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedManifestWatcher)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
    ResolvePermanent("Parsed Manifest Watcher", owner: p1)
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "manifests the top card of the library when a modified creature dies" do
    modified = ResolvePermanent("Grizzly Bears", owner: p1)
    modified.add_counter("+1/+1")
    top = p1.library.first
    modified.destroy!
    game.settle!

    face_down = game.battlefield.controlled_by(p1).find { _1.card == top }
    expect(face_down).not_to be_nil
    expect(face_down.power).to eq(2)
    expect(face_down.toughness).to eq(2)
  end

  it "does nothing when an unmodified creature dies" do
    plain = ResolvePermanent("Grizzly Bears", owner: p1)
    top = p1.library.first
    plain.destroy!
    game.settle!

    expect(p1.library.first).to eq(top)
  end
end
