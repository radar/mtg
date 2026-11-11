# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"Creatures you control of the chosen type get +2/+2 and have first strike and trample.\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Rally Stone {3}\nArtifact\nAs ~ enters, choose a creature type.\nCreatures you control of the chosen type get +2/+2 and have first strike and trample.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedRallyStone)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  def choose!(type)
    ResolvePermanent("Parsed Rally Stone", owner: p1)
    game.resolve_choice!(creature_type: type)
    game.tick!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "buffs and grants keywords to your creatures of the chosen type" do
    wingmare = ResolvePermanent("Vryn Wingmare", owner: p1)
    base = wingmare.power
    choose!("Pegasus")

    expect(wingmare.power).to eq(base + 2)
    expect(wingmare).to have_keyword(:first_strike)
    expect(wingmare).to have_keyword(:trample)
  end

  it "leaves creatures of other types alone" do
    bears = ResolvePermanent("Grizzly Bears", owner: p1)
    choose!("Pegasus")

    expect(bears.power).to eq(2)
    expect(bears).not_to have_keyword(:trample)
  end

  it "leaves the opponent's creatures of the chosen type alone" do
    theirs = ResolvePermanent("Vryn Wingmare", owner: p2)
    base = theirs.power
    choose!("Pegasus")

    expect(theirs.power).to eq(base)
    expect(theirs).not_to have_keyword(:first_strike)
  end
end
