# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"{G}{U}, {T}: Double the number of each kind of counter on up to two target creatures and/or artifacts you control.\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Paradox Sculptor {2}{G}{U}\nLegendary Creature — Elf Wizard\n{G}{U}, {T}: Double the number of each kind of counter on up to two target creatures and/or artifacts you control.\n1/4\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedParadoxSculptor)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  let!(:sculptor) { ResolvePermanent("Parsed Paradox Sculptor", owner: p1) }
  let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p1) }
  let!(:amulet) { ResolvePermanent("Mind Stone", owner: p1) }
  let!(:theirs) { ResolvePermanent("Grizzly Bears", owner: p2) }
  let(:ability) { sculptor.activated_abilities.first }

  def count(permanent, type) = permanent.counters.of_type(Magic::Counters[type]).count

  def activate(*targets)
    p1.add_mana(green: 1, blue: 1)
    p1.activate_ability(ability:) { _1.pay_mana(green: 1, blue: 1).targeting(*targets) }
    game.stack.resolve!
  end

  before do
    bears.add_counter(Magic::Counters::Plus1Plus1, amount: 2)
    bears.add_counter(Magic::Counters::Stun)
    amulet.add_counter(Magic::Counters["soul"], amount: 3)
    theirs.add_counter(Magic::Counters::Plus1Plus1)
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "doubles every kind of counter on a creature and an artifact" do
    activate(bears, amulet)

    expect(count(bears, "+1/+1")).to eq(4)
    expect(count(bears, "stun")).to eq(2)
    expect(count(amulet, "soul")).to eq(6)
    expect(sculptor).to be_tapped
  end

  it "may take a single target, or none" do
    activate(bears)
    expect(count(bears, "+1/+1")).to eq(4)
    expect(count(amulet, "soul")).to eq(3)

    sculptor.untap!
    expect { activate }.not_to raise_error
  end

  it "only targets your own creatures and artifacts, at most two, each once" do
    expect(ability.valid_targets?(theirs)).to eq(false)
    expect(ability.valid_targets?(bears, amulet, sculptor)).to eq(false)
    expect(ability.valid_targets?(bears, bears)).to eq(false)
    expect(ability.valid_targets?(bears, amulet)).to eq(true)
  end
end
