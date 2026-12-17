require "spec_helper"

RSpec.describe "Layer 3 text changes (612, 613.1c)" do
  include_context "two player game"
  before { go_to_main_phase! }

  def replace_word(target, from, to)
    source = ResolvePermanent("Grizzly Bears")
    ability = Class.new(Magic::Abilities::Static::TextChange) do
      replaces from, to
      define_method(:applicable_targets) { [target] }
    end
    allow(source).to receive(:static_abilities).and_return([ability.new(source: source)])
    game.tick!
    source
  end

  it "changes a printed basic land type and intrinsic mana ability without changing its name" do
    land = ResolvePermanent("Forest")
    source = replace_word(land, Magic::Types::Lands::Forest, Magic::Types::Lands::Island)
    expect(land.name).to eq("Forest")
    expect(land.type?("Island")).to be(true)
    expect(land.activated_abilities.first).to be_a(Magic::Types::Lands::Island::ManaAbility)
    source.destroy!
    game.tick!
    expect(land.type?("Forest")).to be(true)
  end

  it "changes printed words on an Aura before later layers, then expires" do
    target = ResolvePermanent("Grizzly Bears")
    aura = ResolvePermanent("Kenriths Transformation")
    aura.attach_to!(target)
    aura.change_text!(from: "Elk", to: "Bird")
    aura.change_text!(from: :green, to: :red)
    game.tick!
    expect(target.colors).to eq([:red])
    expect(target.type?("Bird")).to be(true)
    current_turn.end!
    current_turn.cleanup!
    resolve_cleanup_discards!
    game.tick!
    expect(target.colors).to eq([:green])
    expect(target.type?("Elk")).to be(true)
  end

  it "rejects changes between unrelated categories" do
    target = ResolvePermanent("Grizzly Bears")
    expect { target.change_text!(from: "Bear", to: :green) }.to raise_error(ArgumentError)
  end

  it "composes changes in timestamp order and leaves the copiable card intact" do
    bear = ResolvePermanent("Grizzly Bears")
    replace_word(bear, "Bear", "Elf")
    replace_word(bear, "Elf", "Bird")
    expect(bear.type?("Bird")).to be(true)
    expect(bear.card.type?("Bear")).to be(true)
    expect(bear.name).to eq("Grizzly Bears")
  end
end
