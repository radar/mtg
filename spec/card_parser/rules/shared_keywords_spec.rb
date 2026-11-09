# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Extort, Afterlife, Evoke, Overload, Replicate and Emerge" do
  def source_for(text) = Magic::CardGenerator.generate(Magic::CardParser.parse(text))

  it "writes extort as a SpellCast handler" do
    source = source_for("Test Priest {1}{W}\nCreature — Human Cleric\nExtort\n1/2\n")
    expect(source).to include("Events::SpellCast => TriggeredAbility::Extort")
  end

  it "writes afterlife, evoke and replicate calls" do
    expect(source_for("Test Spirit {W}\nCreature — Spirit\nAfterlife 1\n1/1\n")).to include("keywords :afterlife")
    expect(source_for("Test Giant {3}{U}\nCreature — Giant\nEvoke {2}{U}\n3/3\n")).to include('evoke "{2}{U}"')
    expect(source_for("Test Bolt {R}\nInstant\nReplicate {1}\nTest Bolt deals 1 damage to any target.\n")).to include("replicate_mana generic: 1")
    expect(source_for("Test Bolt {R}\nInstant\nReplicate—Pay {E}{E}{E}.\nTest Bolt deals 1 damage to any target.\n")).to include("replicate_energy 3")
  end

  it "writes overload" do
    source = source_for("Test Fangs {1}{G}\nSorcery\nOverload {4}{G}{G}\nTarget creature gets +1/+1 until end of turn.\n")
    expect(source).to include("overload generic: 4, green: 2")
  end

  it "writes emerge as an alternative cost and a sacrifice type" do
    source = source_for("Test Horror {8}\nCreature — Eldrazi\nEmerge from artifact {5}{B}{B}\n5/5\n")
    expect(source).to include("def alternative_cost = Costs::Mana.new(generic: 5, black: 2)", 'def emerge_from = "Artifact"')
  end
end
